extends RefCounted

# One instance per pawn. Both host simulation and client prediction use physics time.
const BASE=9.6
const CAP=16.8
const LOW_RISE=2.85
const BUFFER=.18
const LINK=.18
const AIR=.52
const AUTO=2048
const FORWARD=1
const LEFT=2
const BACK=3
const RIGHT=4
const TAPS=[Vector3.ZERO,Vector3.FORWARD,Vector3.LEFT,Vector3.BACK,Vector3.RIGHT]
var hops=0
var low=false
var buffer=0.
var land=0.
var carry=0.
var blocked=0.
var air=0.
var age=0.
var prev_move=Vector2.ZERO
var stamp=0
var tap=0
var lateral=0
var lateral_time=0.
var reverse_arc=0.
var turn_target=Vector3.ZERO
var locked=0.
var ref_yaw=0.
var turn_reward=false
var ts_active=false
var banner=""
var banner_time=0.
var grade=""
var grade_time=0.
var launch_speed=0.
var rises=0
var ts_count=0
var rs_count=0
var lurch_count=0
var timed_count=0



func break_chain():
	hops=0
	low=false
	land=0.
	carry=0.
	air=0.
	lateral_time=0.
	turn_reward=false
	ts_active=false
	locked=0.
	reverse_arc=0.
	grade_time=0.
	banner_time=0.


func stop():
	break_chain()
	buffer=0.


func wall():
	stop()
	blocked=.14


func start_frame(dt,move,flags,pressed):
	blocked=maxf(0.,blocked-dt)
	buffer=BUFFER if pressed else maxf(0.,buffer-dt)
	air=maxf(0.,air-dt)
	locked=maxf(0.,locked-dt)
	banner_time=maxf(0.,banner_time-dt)
	grade_time=maxf(0.,grade_time-dt)
	lateral_time=maxf(0.,lateral_time-dt)
	age+=dt
	if land>0:
		land=maxf(0.,land-dt)
		if land<=0:break_chain()
	# A direction press is repeated with its sequence until the next one. Short taps
	# survive a lost datagram; holding a key cannot create repeat boosts.
	tap=0
	var serial=flags>>15
	if serial!=stamp:
		stamp=serial
		tap=(flags>>12)&7
		if tap>RIGHT:tap=0
	if serial==0:
		if move.x<-.35 and prev_move.x>=-.35:tap=LEFT
		elif move.x>.35 and prev_move.x<=.35:tap=RIGHT
		elif move.y<-.35 and prev_move.y>=-.35:tap=FORWARD
		elif move.y>.35 and prev_move.y<=.35:tap=BACK
	prev_move=move


func show(label):
	banner=label
	banner_time=.46


func launch(yaw,move,compressed,slide_jump,speed,manual):
	var chained=land>0 and hops>0 and compressed
	var next_speed=speed
	if compressed:
		var timed=chained and manual
		if timed:timed_count+=1
		var bonus=0.
		if chained:
			# At most one steering reward and one timed press per landing.
			bonus=(1.65 if turn_reward else 0.)+(1.15 if timed else 0.)
			next_speed=maxf(speed,carry)
			if bonus==0:next_speed=maxf(BASE,next_speed-.52)
		next_speed=clampf(maxf(BASE,next_speed)+bonus,BASE,CAP)
		hops=hops+1 if chained else 1
		rises+=1
		grade="精准" if timed else ("变向" if chained and turn_reward else "连跳")
		grade_time=.38
	elif slide_jump:
		hops=1
	else:
		hops=0
	launch_speed=next_speed
	low=compressed
	land=0.
	carry=0.
	age=0.
	buffer=0.
	air=AIR
	ref_yaw=yaw
	turn_reward=false
	ts_active=false
	reverse_arc=0.
	locked=0.
	if absf(move.x)>.45 and (not chained or lateral_time<=0.):
		lateral=LEFT if move.x<0 else RIGHT
		lateral_time=.48
	return next_speed


func touchdown(speed):
	air=0.
	reverse_arc=0.
	locked=0.
	if hops>0 and speed>3.:
		land=LINK
		carry=minf(speed,CAP)
	else:break_chain()


func steer(dt,hor,direction,move,yaw):
	var speed=hor.length()
	if speed<.25:return hor
	var basis=Basis(Vector3.UP,yaw)
	var fwd=-basis.z
	var old=hor/speed
	if air>0 and tap!=0:
		var target=basis*TAPS[tap]
		var side=tap==LEFT or tap==RIGHT
		var reverse=side and lateral_time>0 and lateral!=tap
		if side:
			lateral=tap
			lateral_time=.48
		var dot=clampf(old.dot(target),-1.,1.)
		reverse_arc=0.
		if reverse and dot<.58:
			# Rapid opposite strafes carry the velocity through a short forward/back arc.
			turn_target=target
			reverse_arc=.083
			locked=.172
			rs_count+=1
			turn_reward=true
			show("RS")
		elif dot<.995:
			hor=target*speed
			locked=.126 if side or tap==BACK else 0.
			if dot<.82:turn_reward=true
			if tap==FORWARD and absf(angle_difference(ref_yaw,yaw))>.20:
				show("TS")
				ts_count+=1
			else:
				show("LURCH")
				lurch_count+=1
		ts_active=false
		ref_yaw=yaw
	if reverse_arc>0.:
		var angle=hor.signed_angle_to(turn_target,Vector3.UP)
		if absf(angle)>2.8:
			var via=fwd if move.y<.2 else -fwd
			var through=hor.signed_angle_to(via,Vector3.UP)
			if through*angle<0.:angle-=signf(angle)*TAU
		hor=hor.rotated(Vector3.UP,angle*minf(1.,dt/reverse_arc))
		reverse_arc=maxf(0.,reverse_arc-dt)
		if reverse_arc<=0.:hor=turn_target*speed
		return hor
	if locked>0.:
		ref_yaw=yaw
		return hor
	if air>0. and move.y<-.25:
		var diff=absf(angle_difference(ref_yaw,yaw))
		if diff>.24 or ts_active:
			if not ts_active:
				ts_active=true
				ts_count+=1
				show("TS")
			if diff>.5:turn_reward=true
			return fwd*speed
	else:
		ts_active=false
		ref_yaw=yaw
	if direction.length()>.15:
		var angle=hor.signed_angle_to(direction,Vector3.UP)
		var rate=7.6 if low else 5.8
		hor=hor.rotated(Vector3.UP,clampf(angle,-dt*rate,dt*rate))
	return hor
