Local patch of swipe_to_action 0.3.0 (MIT, https://inex.dev/inex/swipe_to_action).
Read system gesture insets on pointer down. The upstream post-frame callback
can run after a timeline item has been disposed during a resize.
Return to the hosted dependency once upstream handles this case.
