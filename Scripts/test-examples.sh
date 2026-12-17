#!/usr/bin/env bash
#
# test-examples.sh: the gate of the example apps.
#
# Each example is a committed Xcode project, `Examples/<AppName>/<AppName>.xcodeproj`. Its
# source folders are synchronized folders, so a new source file needs no project change. For
# each example, the script:
#
#   1. builds the app with `xcodebuild -scheme <AppName> build`,
#   2. runs the UI tests of the scheme with `xcodebuild -scheme <AppName> test`.
#
# The UI tests bring the app to the front, so step 2 holds EditorKit's UI test gate of the
# Mac through `ui-test-gate`, as the UI test runs of Testudo and EditorKit do. While another
# run holds the gate, the script waits and names the holder, and the wait has a limit. Step 1
# launches no app, so it runs outside the gate. The gate goes when step 2 ends, and at exit,
# SIGINT or SIGTERM.
#
# The UI tests drive the app through XCUIApplication. The process that runs this script must
# have the Accessibility and the Automation permissions, and a user session must be logged in.
#
# Each step has a time limit (EXAMPLE_BUILD_TIMEOUT and EXAMPLE_TEST_TIMEOUT, in seconds),
# because a UI test runner that waits forever uses no CPU and gives no output. At the limit
# the script stops the step, each process that the step started, and each process that runs
# from the DerivedData directory of the example: the app under test and the UI test runner.
# Thus no process of a failed run stays alive and changes the next run.
#
# EXAMPLE_ONLY_TESTING=<Target>/<Class>[/<test>] runs only that part of the UI tests, for a
# failure that is being traced (the `-only-testing` argument of `xcodebuild`).
#
# The results go to `.build/examples/<AppName>/`: one `.xcresult` bundle for the build and
# one for the tests.
#
# Requires Xcode.
#
# Written for the bash 3.2 of macOS.
#
# Usage: Scripts/test-examples.sh [AppName ...]
#   With no argument, each example in EXAMPLES runs. With arguments, only those run.
#
# Usage: Scripts/test-examples.sh --self-test
#   Checks the time limit with `sleep` processes only. It runs no build and no UI test.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly REPO_ROOT

# Each example app.
EXAMPLES=(
    AgentViewKitDemo
)
readonly EXAMPLES

# The time limits of one build and of one test run, in seconds.
readonly BUILD_TIMEOUT="${EXAMPLE_BUILD_TIMEOUT:-1800}"
readonly TEST_TIMEOUT="${EXAMPLE_TEST_TIMEOUT:-900}"

# The time, in seconds, that a process has to end after SIGTERM. Then it gets SIGKILL.
readonly STOP_GRACE_SECONDS=10

# The longest wait for the UI test gate, in seconds. It is the default of `ui-test-gate`,
# and this script passes it so that the time limit of the gate step can count it.
readonly GATE_WAIT_SECONDS=2400

# The time that this process gives its processes to end after SIGTERM, in seconds. The step
# of the gate raises it, because the script under the gate needs time to stop its own step.
stop_grace_seconds="$STOP_GRACE_SECONDS"

# The exit status of a step that its time limit stopped. GNU `timeout` uses the same value.
readonly LIMIT_STATUS=124

# The exit status of the script when it gets SIGINT, SIGTERM or SIGHUP during a step.
readonly INTERRUPTED_STATUS=130

# The exit status of `ui-test-gate` when its wait for the gate ran out and the command did not
# run.
readonly GATE_TIMEOUT_STATUS=75

# The time limit of the command of the self-test, in seconds.
readonly SELF_TEST_LIMIT=1

# The time that each `sleep` process of the self-test sleeps, in seconds. It is much longer
# than SELF_TEST_LIMIT, so only a stop can end the process during the self-test.
readonly SELF_TEST_SLEEP=300

# Tells whether a process runs. A process that ended and waits for its parent does not run.
#
# Arguments: the process id.
is_running() {
    local state
    state="$(ps -o stat= -p "$1" 2>/dev/null || true)"
    case "$state" in
        "" | Z*) return 1 ;;
        *) return 0 ;;
    esac
}

# Writes the process id of each running process in a process group, one on each line.
#
# Arguments: the process group id.
processes_in_group() {
    local pid
    for pid in $(pgrep -g "$1" || true); do
        if is_running "$pid"; then
            echo "$pid"
        fi
    done
}

# Writes the process id of each process of this user whose command line starts with a path
# in a directory, one on each line. The command line of an app starts with the path of its
# executable, so the list holds each process that runs an executable from the directory.
#
# Arguments: the directory.
processes_under() {
    local directory="$1"
    local pid command_line
    ps -ww -x -U "$(id -u)" -o pid= -o command= | while read -r pid command_line; do
        case "$command_line" in
            "$directory"/*) echo "$pid" ;;
        esac
    done
}

# Stops a set of processes. Each process gets SIGTERM. Each process that is alive after
# `stop_grace_seconds` gets SIGKILL.
#
# Arguments: a command that writes the process ids, and its arguments. The function runs the
# command again each second to find the processes that are still alive.
stop_processes() {
    local pids waited=0
    pids="$("$@")"
    [ -n "$pids" ] || return 0
    echo "Stopping:" >&2
    # The ids are numbers, one on each line, so the word splitting gives one argument each.
    # shellcheck disable=SC2086
    ps -o pid= -o command= -p "$(echo $pids | tr ' ' ',')" >&2 || true
    # shellcheck disable=SC2086
    kill -TERM $pids 2>/dev/null || true
    while [ "$waited" -lt "$stop_grace_seconds" ]; do
        sleep 1
        waited=$((waited + 1))
        pids="$("$@")"
        [ -n "$pids" ] || return 0
    done
    # shellcheck disable=SC2086
    kill -KILL $pids 2>/dev/null || true
}

# Waits for a time limit, then stops a process group. It runs in the background, beside the
# command that it watches.
#
# SIGTERM before the limit cancels the wait, and the function ends with status 0. When the
# limit occurs, the function ignores SIGTERM until the group is stopped, and it ends with
# LIMIT_STATUS.
#
# Arguments: the time limit in seconds, then the process group id.
watch_limit() {
    local limit="$1"
    local group="$2"
    local sleep_pid=""
    trap 'kill "$sleep_pid" 2>/dev/null; exit 0' TERM
    sleep "$limit" &
    sleep_pid=$!
    wait "$sleep_pid"
    trap '' TERM
    echo "error: the time limit of $limit seconds occurred. Stopping the process group $group." >&2
    stop_processes processes_in_group "$group"
    exit "$LIMIT_STATUS"
}

# Starts a program in the background, in a new process group. The process is the leader of
# the group, so the process group id is the process id. bash 3.2 cannot make a process group,
# and macOS ships no `setsid` command, so `perl` (which ships with macOS) makes the group and
# then runs the program. The program is a child of the script, so the script can `wait` for
# it. The caller reads the process id from `$!`.
#
# Arguments: the argv[0] of the program (the start of its command line), the program, then
# the arguments of the program.
start_in_new_group() {
    perl -e 'setpgrp(0, 0) or die "setpgrp failed: $!\n";
        my ($name, $program, @arguments) = @ARGV;
        exec { $program } $name, @arguments or die "exec failed: $!\n"' -- "$@" &
}

# Runs a command with a time limit, in seconds.
#
# The command runs in its own process group (see `start_in_new_group`), so that the limit
# stops each process that the command started, and no other process. macOS ships no
# `timeout` command. A process group that is not in the foreground does not get the SIGINT
# of the terminal, so on SIGINT, SIGTERM or SIGHUP of the script the function stops the group
# as the limit does: SIGTERM, then SIGKILL for each process that stays alive.
#
# Arguments: the time limit in seconds, then the command and its arguments.
# Returns: LIMIT_STATUS when the limit stopped the command, else the status of the command.
run_with_limit() {
    local limit="$1"
    shift
    local command_pid watchdog_pid status=0 watchdog_status=0
    start_in_new_group "$1" "$@"
    command_pid=$!
    watch_limit "$limit" "$command_pid" &
    watchdog_pid=$!
    trap 'kill -TERM "$watchdog_pid" 2>/dev/null; stop_processes processes_in_group "$command_pid"; exit "$INTERRUPTED_STATUS"' INT TERM HUP

    wait "$command_pid" || status=$?
    kill -TERM "$watchdog_pid" 2>/dev/null || true
    wait "$watchdog_pid" || watchdog_status=$?
    trap - INT TERM HUP

    if [ "$watchdog_status" -eq "$LIMIT_STATUS" ]; then
        return "$LIMIT_STATUS"
    fi
    return "$status"
}

# Runs one step of an example with a time limit.
#
# XCUITest starts the app under test and the UI test runner through launchd, so they are not
# in the process group of the step, and the limit does not stop them. Their executables are
# in the DerivedData directory of the example. Thus, when the limit occurs, the function also
# stops each process that runs an executable from that directory.
#
# Arguments: the time limit in seconds, the DerivedData directory, then the command and its
# arguments.
# Returns: LIMIT_STATUS when the limit stopped the command, else the status of the command.
run_example_step() {
    local limit="$1"
    local derived_data="$2"
    shift 2
    local status=0
    run_with_limit "$limit" "$@" || status=$?
    if [ "$status" -eq "$LIMIT_STATUS" ]; then
        stop_processes processes_under "$derived_data"
    fi
    return "$status"
}

# The time limit, in seconds, of the fetch of one cached package.
REFRESH_TIMEOUT="${AVK_REFRESH_TIMEOUT:-120}"

# Whether the cached packages were refreshed in this run.
SOURCE_PACKAGES_REFRESHED=0

# The project of the example that `run_example` works on.
EXAMPLE_PROJECT=""

# The commit that the clone of a package has for HEAD, shortened, or `none`.
#
# Argument: the folder of the clone.
clone_head() {
    git -C "$1" rev-parse --short=8 HEAD 2>/dev/null || echo none
}

# Brings each cached package up to date with its remote, and makes `xcodebuild` follow it.
#
# `xcodebuild` keeps two records of the commit that a package which follows a branch had when
# it was resolved: `workspace-state.json` in the folder of the clones, and the `Package.resolved`
# of the project (`project.xcworkspace/xcshareddata/swiftpm`, which git ignores). It resolves
# from those records and does not fetch the branch again. Without this step a runner builds the
# example with the commit that the branch had in its first run. The clones are mirrors
# (`+refs/*:refs/*`), so one `git fetch` moves every branch. Only the clones of this family's
# packages (`swissarmyhammer/`) are fetched, and never with `--prune`: a tag that a third
# party removed stays in the cache for the packages that still require it. The function fetches, removes the
# two records, and so the resolution that follows reads the new head of each branch. It prints
# the head of each clone that moved, so a log shows what the build got. A package that does not
# answer in time stays as it is, and the build goes on with a warning.
#
# Arguments: the folder of the clones (`SourcePackages`), then the project of the example.
refresh_source_packages() {
    local source_packages="$1"
    local project="$2"
    local repository before after status moved=0
    [ "$SOURCE_PACKAGES_REFRESHED" -eq 0 ] || return 0
    SOURCE_PACKAGES_REFRESHED=1
    for repository in "$source_packages"/repositories/*/; do
        [ -f "$repository/HEAD" ] || continue
        # Only the packages of this family follow a branch. A package of another owner is a
        # pinned version, and a fetch that prunes would delete a tag that its users still need.
        case "$(git -C "$repository" config --get remote.origin.url 2>/dev/null)" in
            *swissarmyhammer/*) ;;
            *) continue ;;
        esac
        before="$(clone_head "$repository")"
        status=0
        run_with_limit "$REFRESH_TIMEOUT" git -C "$repository" fetch --quiet origin || status=$?
        if [ "$status" -ne 0 ]; then
            echo "warning: could not bring $(basename "$repository") up to date (status $status)" >&2
            continue
        fi
        after="$(clone_head "$repository")"
        if [ "$before" != "$after" ]; then
            echo "package $(basename "$repository"): $before -> $after"
            moved=1
        fi
    done
    echo "packages brought up to date; $( [ "$moved" -eq 1 ] && echo "some moved" || echo "none moved" )"
    rm -f "$source_packages/workspace-state.json" \
        "$project/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
}

# Runs `xcodebuild` for one example, with a time limit.
#
# EditorKit uses Swift macros. A build with no person to approve them must skip
# the macro and the plugin validation. The SwiftPM prebuilts stay off: on Xcode 27.2 the
# prebuilt swift-syntax fails with `SDK does not match`.
#
# The clones of the packages stay on the runner, outside the DerivedData directory, which
# every run makes new. A run checks out the agent graph (mlx-swift, llama-cpp-swift, the
# Router and about 40 more packages) from GitHub the first time only; after that it fetches
# a package when its pin changed. A run that stops while it waits for GitHub does not
# depend on a clean network again. `AVK_SOURCE_PACKAGES_DIR` names another folder.
#
# Arguments: the time limit in seconds, the DerivedData directory, then the other arguments
# of xcodebuild.
run_xcodebuild() {
    local limit="$1"
    local derived_data="$2"
    shift 2
    local source_packages="${AVK_SOURCE_PACKAGES_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/avk-examples/SourcePackages}"
    mkdir -p "$source_packages" || return 1
    refresh_source_packages "$source_packages" "$EXAMPLE_PROJECT"
    run_example_step "$limit" "$derived_data" xcodebuild -skipMacroValidation \
        -skipPackagePluginValidation -IDEPackageEnablePrebuilts=NO \
        -derivedDataPath "$derived_data" -clonedSourcePackagesDirPath "$source_packages" "$@"
}

# Builds the project of one example, and runs its UI tests.
# Returns non-zero when the example has no project, or when a step fails.
run_example() {
    local app_name="$1"
    local example_dir="$REPO_ROOT/Examples/$app_name"
    local project="$example_dir/$app_name.xcodeproj"
    local results="$REPO_ROOT/.build/examples/$app_name"
    local derived_data="$results/DerivedData"
    EXAMPLE_PROJECT="$project"

    if [ ! -d "$project" ]; then
        echo "error: no example named $app_name. Expected $project" >&2
        return 1
    fi

    # `set -e` has no effect in a function that runs in an `if` condition, so each step
    # returns on its own failure.
    mkdir -p "$results" || return 1
    # xcodebuild does not write over a result bundle that exists.
    rm -rf "$results/$app_name-build.xcresult" "$results/$app_name-test.xcresult" || return 1

    echo "==> $app_name: build"
    run_xcodebuild "$BUILD_TIMEOUT" "$derived_data" -project "$project" -scheme "$app_name" \
        -destination 'platform=macOS' \
        -resultBundlePath "$results/$app_name-build.xcresult" build || return 1

    echo "==> $app_name: UI tests"
    run_ui_tests "$app_name" "$project" "$results" "$derived_data"
}

# Runs the UI tests of one example under the UI test gate of the Mac, which EditorKit's
# `ui-test-gate` command holds exclusive. The app comes to the front and takes keys, so no
# hosted test, capture or UI class of any run makes a window key during the step.
#
# The gate runs a command, not a shell function. So the gate runs this script again with
# `--ui-tests`. The time limit of the step thus starts after the wait for the gate.
#
# `run_with_limit` hands a signal of this script on to the gate, which hands it on to the
# script under it. Its limit is a last resort: the wait, the step and the stop of the step.
#
# Arguments: the name of the example, its project, its results directory, then its
# DerivedData directory.
# Returns: non-zero when the gate cannot be built or held, else the status of the step.
run_ui_tests() {
    run_with_limit "$BUILD_TIMEOUT" swift build --package-path "$REPO_ROOT" --product ui-test-gate || return 1
    local status=0
    local limit=$((GATE_WAIT_SECONDS + TEST_TIMEOUT + 3 * STOP_GRACE_SECONDS))
    stop_grace_seconds=$((2 * STOP_GRACE_SECONDS))
    run_with_limit "$limit" swift run --skip-build --package-path "$REPO_ROOT" ui-test-gate \
        --timeout "$GATE_WAIT_SECONDS" -- \
        "$REPO_ROOT/Scripts/test-examples.sh" --ui-tests "$@" || status=$?
    stop_grace_seconds="$STOP_GRACE_SECONDS"
    if [ "$status" -eq "$GATE_TIMEOUT_STATUS" ]; then
        echo "The wait for the UI test gate ran out, so the UI tests did not run." >&2
    fi
    return "$status"
}

# Runs the UI tests of one example. The script runs this under the UI test gate.
#
# Arguments: the name of the example, its project, its results directory, then its
# DerivedData directory.
# Returns: the status of the step.
run_ui_tests_under_gate() {
    local app_name="$1"
    local project="$2"
    local results="$3"
    local derived_data="$4"
    run_xcodebuild "$TEST_TIMEOUT" "$derived_data" -project "$project" -scheme "$app_name" \
        -destination 'platform=macOS' \
        ${EXAMPLE_ONLY_TESTING:+"-only-testing:$EXAMPLE_ONLY_TESTING"} \
        -resultBundlePath "$results/$app_name-test.xcresult" test
}

# Starts a `sleep` process outside the process group of the script, as launchd starts an app.
# The command line of the process starts with a path, as the command line of an app starts
# with the path of its executable. The path needs no file.
#
# Arguments: the path. Writes the process id.
start_detached_sleep() {
    local path="$1"
    start_in_new_group "$path" sleep "$SELF_TEST_SLEEP" </dev/null >/dev/null 2>&1
    echo "$!"
}

# Writes one result line of the self-test. Returns non-zero when the check failed.
#
# Arguments: "running" or "stopped" (the state that the check expects), the process id, then
# the name of the process.
check_process_state() {
    local expected="$1"
    local pid="$2"
    local name="$3"
    local actual="stopped"
    if is_running "$pid"; then
        actual="running"
    fi
    if [ "$actual" = "$expected" ]; then
        echo "ok: $name is $actual"
        return 0
    fi
    echo "not ok: $name is $actual, expected $expected"
    return 1
}

# The temporary directory of the self-test, and the ids of the processes that it started. The
# EXIT trap of the self-test reads them after `self_test` returns, so they are not local.
self_test_work=""
self_test_pids=""

# Stops each process that the self-test started, and removes its temporary directory. The
# self-test runs it at exit, also when a check fails or the script gets a signal.
stop_self_test_processes() {
    # The ids are numbers, so the word splitting gives one argument each.
    # shellcheck disable=SC2086
    [ -z "$self_test_pids" ] || kill -KILL $self_test_pids 2>/dev/null || true
    [ -z "$self_test_work" ] || rm -rf "$self_test_work"
}

# Checks the time limit of an example step with `sleep` processes only. It starts:
#
#   - a command whose child sleeps, in the process group of the step,
#   - a fake app under test and a fake UI test runner, outside the process group, with paths
#     in a temporary DerivedData directory,
#   - one sleeping process outside the process group and outside that directory.
#
# Then it runs the command with the time limit SELF_TEST_LIMIT. The limit must stop the
# command, its child, the fake app and the fake runner. The process outside the directory
# must stay alive, because the script stops only the processes that it started or that run
# from the DerivedData directory of the example. Then a signal stops a step with a process
# that ignores SIGTERM, and that process must not stay alive.
self_test() {
    local products child_pid_file status=0 failed=0
    local app_pid runner_pid outside_pid child_pid stepper_pid stubborn_pid stubborn_pid_file
    trap stop_self_test_processes EXIT
    self_test_work="$(mktemp -d)"
    products="$self_test_work/DerivedData/Build/Products/Debug"
    child_pid_file="$self_test_work/child.pid"
    stubborn_pid_file="$self_test_work/stubborn.pid"
    app_pid="$(start_detached_sleep "$products/AgentViewKitDemo.app/Contents/MacOS/AgentViewKitDemo")"
    runner_pid="$(start_detached_sleep \
        "$products/AgentViewKitDemoUITests-Runner.app/Contents/MacOS/AgentViewKitDemoUITests-Runner")"
    outside_pid="$(start_detached_sleep "$self_test_work/Outside/sleep")"
    self_test_pids="$app_pid $runner_pid $outside_pid"

    # The inner `bash` expands "$1" and "$2" (its own arguments), so the quotes are single.
    # shellcheck disable=SC2016
    run_example_step "$SELF_TEST_LIMIT" "$self_test_work/DerivedData" bash -c \
        'sleep "$1" </dev/null >/dev/null 2>&1 & echo "$!" >"$2"; wait' \
        self-test-command "$SELF_TEST_SLEEP" "$child_pid_file" || status=$?
    child_pid="$(cat "$child_pid_file")"
    self_test_pids="$self_test_pids $child_pid"

    if [ "$status" -eq "$LIMIT_STATUS" ]; then
        echo "ok: the step ended with the limit status $LIMIT_STATUS"
    else
        echo "not ok: the step ended with status $status, expected $LIMIT_STATUS"
        failed=1
    fi
    check_process_state stopped "$child_pid" "the child of the command" || failed=1
    check_process_state stopped "$app_pid" "the app under test" || failed=1
    check_process_state stopped "$runner_pid" "the UI test runner" || failed=1
    check_process_state running "$outside_pid" "the process outside DerivedData" || failed=1

    # The inner `bash` expands "$1" and "$2" (its own arguments), so the quotes are single. It
    # ignores SIGTERM, so only SIGKILL can stop it, and its first `sleep` lets the trap of
    # `run_with_limit` go in place before the test sends the signal.
    # shellcheck disable=SC2016
    (run_with_limit "$SELF_TEST_SLEEP" bash -c \
        'trap "" TERM; sleep 1; echo "$$" >"$2"; while :; do sleep "$1"; done' \
        self-test-stubborn "$SELF_TEST_LIMIT" "$stubborn_pid_file") &
    stepper_pid=$!
    while [ ! -s "$stubborn_pid_file" ]; do
        sleep 1
    done
    stubborn_pid="$(cat "$stubborn_pid_file")"
    self_test_pids="$self_test_pids $stubborn_pid"
    kill -TERM "$stepper_pid"
    status=0
    wait "$stepper_pid" || status=$?

    if [ "$status" -eq "$INTERRUPTED_STATUS" ]; then
        echo "ok: the signal ended the step with the status $INTERRUPTED_STATUS"
    else
        echo "not ok: the signal ended the step with status $status, expected $INTERRUPTED_STATUS"
        failed=1
    fi
    check_process_state stopped "$stubborn_pid" "the process that ignores SIGTERM" || failed=1

    if [ "$failed" -ne 0 ]; then
        echo "FAIL self-test"
        return 1
    fi
    echo "PASS self-test"
}

main() {
    if [ "${1:-}" = "--self-test" ]; then
        self_test
        return
    fi

    if [ "${1:-}" = "--ui-tests" ]; then
        shift
        run_ui_tests_under_gate "$@"
        return
    fi

    local selected=("$@")
    if [ $# -eq 0 ]; then
        selected=("${EXAMPLES[@]}")
    fi

    local failed=""
    local app_name
    for app_name in "${selected[@]}"; do
        if run_example "$app_name"; then
            echo "PASS $app_name"
        else
            echo "FAIL $app_name"
            failed="$failed $app_name"
        fi
    done

    if [ -n "$failed" ]; then
        echo
        echo "The example gate failed for:$failed"
        echo "See .build/examples/<AppName>/ for the .xcresult bundles."
        return 1
    fi

    echo
    echo "The example gate passed."
}

main "$@"
