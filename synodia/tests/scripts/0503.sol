level 5-3
steps 14
states 18953
goto 0 13,1
expect dev=1 tilt=0 items=50:0|109:0| lit=0
goto 1 13,4
expect dev=3 tilt=0 items=50:0|109:0| lit=0
goto 2 2,2
pick 2 2,3
expect dev=3 tilt=0 items=b2|109:0| lit=0
goto 2 4,2
place 2 4,3 links=- jam=-
expect dev=3 tilt=0 items=52:0|109:0| lit=0
goto 2 12,6
pick 2 13,6
expect dev=3 tilt=0 items=52:0|b2| lit=0
goto 2 10,3
expect dev=3 tilt=0 items=52:0|b2| lit=0
goto 0 14,1
expect dev=1 tilt=0 items=52:0|b2| lit=0
goto 0 10,3
expect dev=1 tilt=0 items=52:0|b2| lit=0
goto 1 13,3
expect dev=1 tilt=0 items=52:0|b2| lit=0
goto 1 10,3
swap 1
expect dev=1 tilt=0 items=58:0|b2| lit=0
goto 2 2,1
place 2 1,1 links=- jam=gx
expect dev=5 tilt=0 items=58:0|17:0| lit=0
goto 0 3,7
expect dev=5 tilt=0 items=58:0|17:0| lit=0
goto 1 4,7
expect dev=5 tilt=0 items=58:0|17:0| lit=0
goto 2 3,9
expect dev=5 tilt=0 items=58:0|17:0| lit=0
