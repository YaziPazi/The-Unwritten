extends Region1Room
## R2, the long hall: no enemies. The note pinned to a door and the reading lamp: the save point, and
## where Inky comes back to if the Overdue beats him (spawn "lamp").


const SCRAPES := Rect2(60, 104, 40, 36)  # the scrape marks and torn paper on the floor (no zone in the layout)


func _build() -> void:
	setup("r2")
	finish()
	add_child(Readable.new(SCRAPES, "read_ruin_scrapes"))
