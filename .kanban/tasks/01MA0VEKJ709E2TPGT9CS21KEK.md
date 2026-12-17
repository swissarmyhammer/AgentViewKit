---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffe280
title: 'Paths gallery: the narrow picture uses the smallest width the chat column can have in the app, not 72 pt'
---
At 72 pt no card holds (the terminal header cuts its right edge, a permission command wraps per letter), so the narrow picture does not show what a person can get. Find the smallest width the chat column / thread can have in the app (window minimum, split view minimum) and use it as the narrow width of the Paths gallery and of PathPlacesHostedTests narrow case where the place is a card; keep 72 pt only for bare chips. Say per place what shows at that width. #paths #tests