# Last Line of Defense — Main Menu

## Roblox Studio installation

In Edit mode, insert **LLODMainMenu.rbxmx** into StarterPlayer → StarterPlayerScripts. Insert **LLODRoleServer.rbxmx** into ServerScriptService. Replace any previous menu folder after backing up local customizations. Install one copy of each folder. Test persistence in a published test experience with Studio API access enabled and its own test data.

## Navigation and UI

START → FactionSelection → RoleSelection → PreDeployment. BACK on the role page restores faction selection. The pre-deployment placeholder returns to role selection when activated. STORE retains the existing external Navigation.handler contract. Navigation.Requested emits the route and its payload. For RoleSelection the payload from a faction card is the faction ID. For PreDeployment the payload is the server-accepted role snapshot. MenuSession.role contains id, faction, title and, for a progressing role, rank with cumulative EXP, next threshold and progress from 0 to 1. Gameplay servers must validate gameplay actions independently of this client snapshot.

## Source hierarchy and changes

| Files | Responsibility |
| --- | --- |
| Layout, FactionLayout, Motion, Factions, Theme | Existing Page 1 and 2 layouts, appearance and motion from the delivered workspace package |
| Main.client, Navigation, MenuSession | Updated page mounting, navigation routes and accepted session payload |
| RoleSelectionLayout, RoleSelectionController | Horizontal row of nine reusable cards, longer role descriptions, scrolling, focus and server refresh |
| Server/RoleConfig | Faction names, descriptions, per-faction image references, role gates, capacity and five shared pass IDs |
| Server/ProgressionConfig, Server/Progression | Approved rank tables and cumulative EXP calculations |
| Server/Profiles | Versioned persistence and duplicate reward protection |
| Server/Gamepasses, Server/RoleService.server | Cached marketplace lookups, price checks, ownership and per-server leadership reservations |
| build.py, tests/validate.py | Package generation and offline validation |
| LLODMainMenu.rbxmx, LLODRoleServer.rbxmx | Studio client and server imports |

The four December 2 source documents govern these settings: Rank and EXP Progression v1.3, Role Selection Register v1.1, Currency Prices and Unlocks v1.3, and Gamepass Pricing Master Plan v1.4. Supply approved artwork and gamepass IDs in Server/RoleConfig. ID zero disables a purchase. Planning prices are for configuration review. Only marketplace metadata supplies display prices. Earned access and verified ownership suppress purchase actions.

## Account data

The repository contained no compatible player data service. Schema 1 uses DataStore LLOD_RoleProgression, keyed by decimal UserId. The exp table has crew, pilot, assault, recon, tactics and special balances. Missing balances default to zero. Unsupported schemas and malformed balances fail closed. UpdateAsync merges changes with the stored record, including unknown fields such as legacy Command EXP. If production already uses another store, map its keys and review migration against a backup before rollout. Legacy Command EXP has no approved conversion.

Trusted server reward producers call Profiles.reward(player, track, positiveIntegerAmount, producer, sequence). Use a stable producer key and consecutive sequence numbers beginning at 1 for each player and producer. Retry the same sequence after a failure. The atomic transaction ignores completed sequences and rejects gaps. Purchasing a pass only refreshes the ownership check. Leadership seats last until another role is accepted or the player leaves the server.

## Validation

Run python build.py, then python tests/validate.py with luau and luau-compile on PATH. The offline suite compiles all scripts, compares packaged sources, exercises both factions, rank boundaries, earned access, leadership contention, invalid selections, missing passes and unavailable profiles with mocked services.

Studio acceptance remains pending. Use desktop and mobile emulation and a controller to reach every card, read the full description and return through BACK. Repeat the flow after respawn. Use two players at mastery to contend for the same leadership seat. Test datastore outage, duplicate rewards and rejoin in the test experience. With director-supplied test pass IDs, verify platform pricing, purchase cancellation, completed ownership and earned-access suppression. Capture desktop and mobile screenshots there.
