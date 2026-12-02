# Page 2 integration

| Existing file modified | Reason |
| --- | --- |
| Main.client.luau | Mount Page 2 beside Page 1, reuse the backdrop, clear stale focus, and focus BACK when entering with a controller. |
| Navigation.luau | Handle internal START/BACK routes and external faction requests with one shared transition lock. Preserve the store callback and Page 1 visibility query. |
| README.md | Document installation, module dependencies, configuration, routes, session lifetime and regression checks for both pages. |
| LLODMainMenu.rbxmx | Include all eight script instances and updated sources for Studio import. |
| LLODMainMenu.zip | Distribute the complete updated package and documentation. |

Added FactionLayout.luau for Page 2, Factions.luau for both card definitions, MenuSession.luau for the temporary selection, and this changelog. Page 1's Layout.luau and the shared Theme.luau and Motion.luau are reused as delivered.

## Phase 3 — Role selection

Integrated the delivered Page 1 and 2 package with a horizontal nine-card role page and a pre-deployment handoff. Added expanded descriptions, six saved EXP balances, faction-specific rank titles, five configurable account entitlements and server-validated leadership slots. See README for installation, changed files and validation scope.
