# LLOD menu package

START opens Faction Selection. BACK returns to the main menu. Selecting either card records its faction for this client and requests Role Selection. STORE continues to request the general store.

## Installation

In Studio Edit mode, insert LLODMainMenu.rbxmx under StarterPlayer → StarterPlayerScripts using **Insert from File**. For an upgrade, keep a backup of any customizations and replace the previous LLODMainMenu folder. Install only one copy. Press **Play** to run the LocalScript. Each client receives its own menu in PlayerGui.

For manual installation, create the following siblings in StarterPlayerScripts/LLODMainMenu and paste the matching .luau source into each. Name the LocalScript Main.

| Instance | Type | Responsibility and dependencies |
| --- | --- | --- |
| Main | LocalScript | Mount both layouts, switch screens and manage focus via Navigation |
| Layout | ModuleScript | Page 1 and shared background, using Theme and Motion |
| FactionLayout | ModuleScript | Page 2, using Theme, Motion and Factions |
| Navigation | ModuleScript | Route dispatch and transition lock, using Theme and MenuSession |
| MenuSession | ModuleScript | Validate and remember the accepted faction using Factions |
| Factions | ModuleScript | Ordered IDs, names, colors and image references |
| Theme | ModuleScript | Shared typography, palette, timing, stage and version |
| Motion | ModuleScript | Tween and reveal helpers |

## Presentation

Edit Theme for the background image, optional mountPreview(hostFrame) callback, typography, build stage and version. Edit the image field of either Factions entry to supply approved artwork as an rbxassetid URI. Empty images show muted navy and olive placeholders. Both cards use the same layout and animation. The image, name and SELECT area belong to one input target. On gamepad, Page 2 initially focuses BACK.

CSG appears left and Bunker right when at least 450 pixels of safe content width are available. Narrower windows stack CSG above Bunker and allow vertical scrolling. The footer follows both cards.

## Navigation interface

Require Navigation and MenuSession from the live folder in LocalPlayer.PlayerScripts. Navigation.request(route, factionId?) returns true once for an accepted request. Requests during a transition, from the wrong page or with an invalid faction are rejected. Internal transitions own the input lock through the short reveal.

| From | Route | Effect |
| --- | --- | --- |
| MainMenu | FactionSelection | Show Page 2 over the shared background |
| FactionSelection | MainMenu | Return to Page 1 |
| MainMenu | Store | Dispatch the existing external route |
| FactionSelection | RoleSelection | Validate CSG or Bunker, store it and dispatch the external route with that ID |

Requested(route, factionId?) reports each accepted request. getPage() returns the current route. Changed(mainVisible, route) reports page visibility changes, and isVisible() retains its Page 1 meaning. showMain() cancels pending transitions and restores Page 1. MenuSession.getFaction() starts as nil and returns the last accepted choice even after BACK. A later selection replaces it. State lasts for the current client session.

External integrations can assign nav.handler = function(route, finish, factionId). Existing two-argument store handlers can ignore the third argument. START and BACK are handled internally. For external routes, call finish(true) after the destination owns the screen, or finish(false) to stay on the originating page. Settle each asynchronous path. Stale or repeated completions are ignored. With no handler, the request is observable and the current page remains visible while the short placeholder lock expires.

## Studio test procedure

1. Join, respawn and inspect Page 1. Check its title, START/STORE order, background, footer, focus and introductory motion.
2. In the **client** Command Bar during Play, install this observer.

   ```lua
   local folder = game.Players.LocalPlayer.PlayerScripts:WaitForChild("LLODMainMenu")
   local nav = require(folder.Navigation)
   local session = require(folder.MenuSession)
   nav.Requested:Connect(function(route, id)
       print("Requested", route, id, "current choice", session.getFaction())
   end)
   ```

3. Select START, then BACK. Repeat with a controller. Focus should enter Page 2 on BACK and return to START on Page 1. Verify STORE emits Store.
4. Hover or focus each card. Click the image on one, then the SELECT area on the other. Each accepted action should log RoleSelection once with the matching ID. Test touch and controller A as well.
5. Use Device Emulator in phone portrait, small landscape, tablet and desktop. Check the back control and heading, scroll to both cards and footer, and verify focus follows the controller through the stacked layout. Check console safe areas on a TV.
6. To exercise a pending external transition, assign nav.handler to a function that captures finish. Try alternate cards and BACK before completing. The event count and accepted faction should stay fixed. Test finish(false), then finish(true) on a new request, and nav.showMain(). Invoke an old finish again and confirm it has no effect.
7. Set each card's image separately and change the version in Theme. Restart Play and verify the artwork, both footers and card equality.

## Known limitations

Role Selection and Store need their own destination controllers. The faction value is temporary client UI state. Placeholder colors ship with this release. Native rendering, controller scrolling, physical touch and safe-area behavior require Studio and device testing. Live Studio testing is pending for both pages.
