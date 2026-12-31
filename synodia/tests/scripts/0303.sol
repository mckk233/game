level 3-3
steps 9
states 838615
goto 0 7,5
expect dev=3 tilt=0 items=61:0|63:0|65:0| lit=0
goto 1 1,4
pick 1 1,5
expect dev=1 tilt=0 items=b1|63:0|65:0| lit=0
goto 2 1,5
expect dev=3 tilt=0 items=b1|63:0|65:0| lit=0
goto 1 4,1
place 1 3,1 links=- jam=-
expect dev=3 tilt=0 items=15:0|63:0|65:0| lit=0
goto 1 3,4
pick 1 3,5
expect dev=3 tilt=0 items=15:0|b1|65:0| lit=0
goto 1 4,1
place 1 3,1 links=0,3;8,3 jam=-
expect dev=3 tilt=0 items=15:0|15:0|65:0| lit=4
goto 1 5,4
pick 1 5,5
expect dev=3 tilt=0 items=15:0|15:0|b1| lit=4
goto 1 5,1
place 1 4,1 links=4,0;4,6 jam=-
expect dev=7 tilt=0 items=15:0|15:0|16:0| lit=12
goto 1 9,1
expect dev=7 tilt=0 items=15:0|15:0|16:0| lit=12
