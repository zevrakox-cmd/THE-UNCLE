# Physical enemy-door repair

Observed source defect: Guest body mask1 ignores closed-door solid layer16. Sight/grab and gun rays now respect it, but movement can still pass through. Navigation's existing locked-door break sets the open flag without running the hinge/collider method; its hold flag is also reset after its behavior ticks.

Small repair: include layer16 in the Guest body mask; let nearby forward-facing unlocked interior doors open through their existing API; hold movement while the hinge swings. Reuse the timed break for eligible locked interior doors and call the real open method. Preserve front-door/chained escape gates, bedroom safety policy, catch counter ownership and ending thresholds. Check intervening world collision so a hunter cannot operate a door through a wall.

Risk: physical doors can expose previously hidden navigation stalls. Acceptance: real closed collider blocks the body, unlocked and locked interior doors animate and release collision, front doors stay gated, no remote opening through a wall, and complete authored progression still reaches the ending. Separate fixture validation precedes another whole graphical route.
