# Quest Lantern

## 1.2.2

- Fixed the "QuestLantern has been blocked from an action only available to the Blizzard UI" window, which could open on the map after clicking a "!".
- Clicking a "!" still marks it on the map right away. The game's own map pin and its arrow now take over when you close the map.
- Fixed the "Interface action failed because of an AddOn" message when quests appeared on the map in combat.
- In combat, clicking a quest or a "!" no longer switches to another map: the game does not allow addons to do it.

## 1.2.1

- Item tooltips now show quests for quest items only. Everyday items that a quest happens to ask for (cloth, pearls, potions, gear...) keep their normal tooltip.

## 1.2.0

- Item tooltips tell which quest an item is for: your progress if the quest is in your log, whether you have yet to pick it up, or that no quest needs the item anymore. Option "Quests in item tooltips", on by default.
- The tooltip of a "!" says when the quest giver is on the move (caravans, messengers, town criers): the "!" only marks one point of their route.

## 1.1.2

- QuestieDB is now required: without its quest data, most of the addon had nothing to show. The CurseForge app installs it for you. If you install addons by hand, install QuestieDB too, or the game will not load Quest Lantern.
- With "Quests in undiscovered areas" unticked, quest givers who stand between two areas now show once you have discovered the nearest one. Nearly a quarter of them never did, including everyone in Moonglade.

## 1.1.1

- With "Quests in undiscovered areas" unticked, the quests of the six capital cities no longer disappear from the map.

## 1.1.0

- Option "Available quests on all maps": the "!" on the continent and world maps too. Off by default.
- Option "High-level quests": the quests you only lack the level for, with a red "!" and the level they require. Off by default.
- On the continent and world maps, clicking a "!" now opens the zone map, as for your current quests.
- "An Unfortunate End" (Duskwood) shows its "!" again.

## 1.0.1

- Quests that look available but need something the quest data does not know (heirloom rewards, sealed crates, library books...) no longer show a "!".
- Dungeon panel: a quest that exists in several copies, of which you can only do one, now shows once ("The Sparklematic 5200!" in Gnomeregan).

## 1.0.0

For World of Warcraft Forever.

- Your current quests on the continent and world maps too, with the game's own icons.
- The quests you can pick up on the zone map (needs QuestieDB): yellow "!" when useful, gray when low level, a small swirl for dungeon quests.
- Dungeon and raid panel next to the map: levels, quest chains, the step you are on, and where to pick it up.
- Options, from the round button on the map: low-level quests, cloth donations, PvP quests, undiscovered areas.
- English and French.
