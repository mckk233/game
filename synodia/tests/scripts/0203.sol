level 2-3
steps 13
states 3937
goto 0 2,2
pick 0 2,3
expect dev=0 tilt=0 items=b0|74:0| lit=0
goto 1 2,3
pick 1 2,4
expect dev=0 tilt=0 items=b0|b1| lit=0
goto 0 2,1
place 0 1,1 links=- jam=gx
expect dev=4 tilt=0 items=19:0|b1| lit=0
goto 0 10,5
expect dev=12 tilt=0 items=19:0|b1| lit=0
goto 1 9,3
place 1 9,4 links=- jam=gx
expect dev=12 tilt=0 items=19:0|81:0| lit=0
goto 2 1,1
pick 2 1,1
expect dev=12 tilt=0 items=b2|81:0| lit=0
goto 2 8,1
place 2 7,1 links=- jam=gy
expect dev=13 tilt=0 items=25:0|81:0| lit=0
pick 1 9,4
expect dev=9 tilt=0 items=25:0|b1| lit=0
goto 1 9,1
place 1 8,1 links=- jam=gz
expect dev=11 tilt=0 items=25:0|26:0| lit=0
goto 1 16,1
expect dev=11 tilt=0 items=25:0|26:0| lit=0
goto 2 16,2
expect dev=11 tilt=0 items=25:0|26:0| lit=0
goto 0 10,4
expect dev=3 tilt=0 items=25:0|26:0| lit=0
goto 0 16,3
expect dev=3 tilt=0 items=25:0|26:0| lit=0
