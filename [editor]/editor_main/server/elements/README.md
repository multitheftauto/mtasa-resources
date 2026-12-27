# ElementEdit

Use this API inside editor_main server scripts. Pass the acting player as the first argument. Remote event handlers take that player from MTA's `client`. Keep network argument handling in `events.lua`.

```lua
local object = ElementEdit.create(player, "object", "editor_main", {
	model = 1337, position = {100, 200, 10},
})
if object then
	ElementEdit.move(player, object, {position = {101, 200, 10}, scale = 2})
	ElementEdit.setProperties(player, object, {moveX = 5, moveSpeed = 2})
end
```

Creation, cloning and importing return the new element or false. Other edits return a boolean. Use the map element as the target, even when editing through a representation handle.

| Operation | Behaviour |
| --- | --- |
| `create(player, type, resourceName, parameters, options)` | Creates an EDF element. Set `options.attach` to select it for placement. |
| `clone(player, element, options)` | Copies a map element. Optional fields include `rotation`, `attach` and `submode`. |
| `importElement(player, element, resource)` | Copies an external element using a server-chosen EDF resource. |
| `delete(player, element)` | Releases the selection and records a reversible deletion. |
| `move(player, element, changes)` | Accepts position, ZYX rotation, object scale, marker size and marker target. |
| `setProperties(player, element, values, previous)` | Records one patch. Omit previous for direct edits. GUI previews pass the original values of changed fields. A field present only in previous is cleared. |

For a drag, call `select(player, element)`, then `move` as needed, then `drop(player, element, finalChanges)`. The drop releases the lock and commits one movement action. Initial placement belongs to the creation action. A standalone move records its own action.

Map loading reconstructs saved state separately and does not add individual edits to history.
