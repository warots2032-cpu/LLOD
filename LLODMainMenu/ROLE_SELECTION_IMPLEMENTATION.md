# LLOD — Page 3 Role Selection and Progression Implementation

Implementation record, 2 December 2026

## Overview

Page 3 extends the existing LLOD main menu with a horizontally scrolling role carousel, six independent EXP tracks, rank display, entitlement checks and server-validated role selection. Longer card descriptions explain how each role relates to faction progression and access. Pages 1 and 2 remain in the package and provide the route into Page 3.

## Navigation

Players move from Main Menu to Faction Selection, then Role Selection, then a lightweight Pre-deployment placeholder. BACK on Page 3 returns to Faction Selection. A client session receives the role snapshot only after the server accepts the selection. Any gameplay action must be checked by the gameplay server.

## Role access

The nine role cards in each faction use the approved register. Crew and Personnel are free. Pilot and Assault require their Crew EXP thresholds, with optional early access when a valid pass is configured. Leadership requires 36,000 EXP in the matching track and an open faction slot. Premium roles use their own progression track and account entitlement. Ownership never awards EXP or leadership eligibility.

## Progression

The server saves crew, pilot, assault, recon, tactics and special EXP balances in a versioned profile. Standard and premium titles and thresholds follow Rank and EXP Progression v1.3. Faction equivalents share tracks where approved. SR and 24th STS have separate tracks while sharing rank names. Leadership roles have no rank ladder. Rank level, title, next threshold, remaining EXP, percentage and mastery derive from cumulative EXP.

## Entitlements

The five gamepass IDs are intentionally configured as zero until approved IDs are supplied. Zero disables purchase interaction safely. If an ID is configured, MarketplaceService checks verified ownership and actual platform metadata for price. The planning prices in the design documents are not used as platform prices. No passes were created or published as part of this work.

## Data and legacy fields

No compatible player data service was present in the inspected repository. The implementation uses DataStore LLOD_RoleProgression with schema version 1 and defaults missing EXP tracks to zero. Atomic UpdateAsync reward processing tracks producer sequence numbers to ignore duplicates. Existing unknown data fields are preserved. Legacy Command EXP is not converted or removed because no migration rule was approved. Review any existing production store before rollout.

## Studio installation

1. Insert LLODMainMenu.rbxmx under StarterPlayer > StarterPlayerScripts.
2. Insert LLODRoleServer.rbxmx under ServerScriptService.
3. Use a separate test experience and enable Studio API access for persistence tests.
4. Configure approved gamepass IDs and replace image placeholders in Server/RoleConfig.luau.
5. Run python build.py after source changes.

## Validation performed

Luau compile checks passed for package sources. Automated offline checks verified that both RBXMX files match their source modules and exercised the nine-role lists, faction-equivalent ranks, exact rank thresholds, free and EXP access, leadership capacity, invalid identifiers, missing pass IDs, profile loading failures and the maximum premium rank.

Studio validation is pending. Desktop and mobile screenshots, gamepad and touch interaction, real DataStore behavior and MarketplaceService purchase behavior have not been verified in Roblox Studio.

## Source and installation package

GitHub package: https://github.com/warots2032-cpu/LLOD/tree/main/LLODMainMenu
Commit: 2ea65088990a384cc6ce6ccf8a31a03538a26372

Google Drive document: https://docs.google.com/document/d/1KRSts51aG5wsPpLNJp9NGpydBnthLCYhUZNuYUa86vc/edit

