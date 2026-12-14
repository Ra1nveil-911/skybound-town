extends "res://tests/gale_test.gd"

func check_shop(id:int) -> bool:
	var exterior=game.player.position
	await shot("entry"+str(id))
	await door(id,false)
	await tap(KEY_Q)
	await settle(12)
	expect(game.player.position.distance_to(exterior)<.32,"return at same door "+str(id))
	return failures.is_empty()


func story_play():
	await tap(KEY_ENTER)
	var from_apron=[[-17.45,8.12],[-16.9,10.95],[-13.4,13.15],[-10.1,14.4],[-7.5,14.65],[-3.55,13],[-3.3,16],[-3,20],[-3,28],[1,34],[5,37]]
	var coffee=[[9.4,36.25],[14.94,35.9],[15,32.05],[14.98,30.21]]
	var bridge=[[16.2,39.35],[19.4,43.69],[22,46],[33,49],[44,49],[57,49],[64,69],[71,89]]
	var ale=[[69.1,96.4],[70.5,101.5],[72.8,104.68],[75.22,105.9],[76.85,107.71],[78.2,107.74]]
	var launch=[[68.4,105.1],[65,108],[65,117],[65,146],[65,149],[65,156],[65,160]]
	if not await walk("Airport to coffee",from_apron+coffee):return
	if not await check_shop(13):return
	if not await walk("Coffee to tavern on foot",backwards(coffee).slice(1,3)+bridge+ale):return
	if not await check_shop(14):return
	if not await walk("Old pier to gangway",backwards(ale).slice(1,4)+launch):return
	await shot("dock")
	expect(boat.mooring==1,"can board rescue launch from town")
	await tap(KEY_F)
	await shot("wheelhouse")
	await sail(Vector3(70,-3,175),1.1,"outbound")
	await tap(KEY_C)
	await shot("aerial")
	await sail(boat.DOCK[1],3.6,"return")
	await tap(KEY_F)
	expect(game.player.active and not boat.active,"disembark")
	await settle(10)
	if not await walk("return to tavern",backwards(launch)+ale.slice(2)):return
	if not await walk("return to coffee",backwards(ale)+backwards(bridge)+coffee.slice(1)):return
	await walk("cafe eastern link",backwards(coffee).slice(0,3)+[[20.2,34.2],[25.8,31.8],[32.3,31.2],[32,27],[36,20]])
