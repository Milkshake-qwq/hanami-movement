extends Control

const MINT = Color("72fce1")
const PEACH = Color("ff986a")
const NAVY = Color("081328e6")
const DIM = Color("a9bad2")
var host
var font := ThemeDB.fallback_font


func text_at(p: Vector2, value: String, px: int, tint: Color = Color.WHITE) -> void:
	draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)


func tile(x: float, y: float, width: float, height: float) -> void:
	draw_rect(Rect2(x,y,width,height), NAVY)
	draw_rect(Rect2(x,y,4,height), MINT)


func _draw() -> void:
	var flow = host.motor.flow
	tile(36,32,330,78)
	for i in 3:
		draw_line(Vector2(56+10*i,85),Vector2(72+10*i,57),MINT,5,true)
	text_at(Vector2(113,67),"HANAMI  /  MOVEMENT",20)
	text_at(Vector2(114,91),"TRAINING RANGE      01",14,DIM)
	tile(1080,32,324,78)
	text_at(Vector2(1104,65),"GATES    %02d / %02d" % [host.next_gate,host.gates.size()],17)
	text_at(Vector2(1264,65),"%06.2f s" % host.elapsed,18,MINT)
	for i in host.gates.size():
		draw_rect(Rect2(1104+i*46,84,40,5),MINT if i<host.next_gate else Color("465575"))
	draw_circle(size*0.5,4,NAVY)
	draw_circle(size*0.5,2.5,Color.WHITE)
	tile(36,618,350,158)
	text_at(Vector2(58,652),"HORIZONTAL SPEED",15,DIM)
	text_at(Vector2(53,712),"%05.2f" % host.speed,50)
	text_at(Vector2(218,710),"m/s",23,MINT)
	text_at(Vector2(288,672),"BEST",13,DIM)
	text_at(Vector2(286,699),"%05.2f" % host.best,20)
	for i in 30:
		var col := MINT if i<23 else PEACH
		draw_rect(Rect2(58+i*10,735,7,15),col if i<host.speed/flow.CAP*30 else Color("344660"))
	tile(1044,618,360,158)
	text_at(Vector2(1066,651),"STRAFE COUNTERS",15,DIM)
	for i in 3:
		var x := 1066+i*109
		text_at(Vector2(x,685),["TS","RS","LURCH"][i],15,MINT)
		text_at(Vector2(x,728),"%02d" % [flow.ts_count,flow.rs_count,flow.lurch_count][i],33)
	text_at(Vector2(1066,755),"R    Reset       /       Esc    Release mouse",15,DIM)
	draw_rect(Rect2(447,711,546,65),NAVY)
	text_at(Vector2(469,750),"WASD    Move     /     Shift    Sprint     /     Ctrl + Space    Hop",17)
	if host.next_gate == host.gates.size():
		tile(523,244,394,70)
		text_at(Vector2(550,289),"FINISH    %06.2f s      R   Retry" % host.elapsed,24,MINT)
	elif flow.banner_time > 0.0 or flow.hops > 0:
		draw_rect(Rect2(611,508,218,47),NAVY)
		var label: String = flow.banner if flow.banner_time > 0.0 else "LOW HOP"
		text_at(Vector2(632,539),label,18,MINT)
		text_at(Vector2(762,539),"× %02d" % flow.hops,18)
