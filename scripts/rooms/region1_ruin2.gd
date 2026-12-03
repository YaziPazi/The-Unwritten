extends Region1Room
## R2, the ruin corridor: no enemies. The note pinned to a door, the scrape marks, and the reading lamp
## (the save point and the place Inky comes back to if the Overdue beats him). PLACEHOLDER visuals.


func _build() -> void:
	setup("region1_ruin2", "ruin", 284)
	west = {"room": "region1_ruin", "spawn": "from_east"}
	east = {"room": "region1_boss", "spawn": "from_west"}
	add_readable(70, "read_ruin_note", "note")
	add_readable(140, "read_ruin_scrapes", "scrapes")
	add_lamp(210, "lamp_r1_lit")
	finish()
