level 3-5
steps 11
states 522
goto 0 3,6
expect dev=3 tilt=0 items=63:0| lit=0
goto 1 3,6
expect dev=7 tilt=0 items=63:0| lit=0
goto 2 3,3
pick 2 3,4
expect dev=7 tilt=0 items=b2| lit=0
goto 2 7,2
place 2 7,3 links=0,3;14,3 jam=-
expect dev=7 tilt=0 items=52:0| lit=4
goto 0 3,5
expect dev=7 tilt=0 items=52:0| lit=4
goto 1 3,5
expect dev=7 tilt=0 items=52:0| lit=4
goto 1 7,1
goto 0 7,3
pick 0 7,3
expect dev=3 tilt=0 items=b0| lit=0
goto 0 11,1
place 0 10,1 links=10,0;9,8 jam=-
expect dev=11 tilt=0 items=25:0| lit=8
goto 0 13,6
expect dev=11 tilt=0 items=25:0| lit=8
goto 1 12,7
expect dev=11 tilt=0 items=25:0| lit=8
goto 2 13,7
expect dev=11 tilt=0 items=25:0| lit=8
