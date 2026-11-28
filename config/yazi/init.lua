-- Touch: tap an entry to highlight it, tap the highlighted entry again to open
-- it (enter a folder / open a file). Right click still opens straight away.
function Entity:click(event, up)
	if up or event.is_middle then
		return
	end

	local hovered = cx.active.current.hovered
	local again = hovered ~= nil and tostring(hovered.url) == tostring(self._file.url)

	ya.emit("reveal", { self._file.url })
	if event.is_right or (event.is_left and again) then
		ya.emit(self._file.cha.is_dir and "enter" or "open", {})
	end
end
