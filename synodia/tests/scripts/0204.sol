level 2-4
steps 9
states 220
goto 0 3,5
expect dev=0 tilt=0 items=67:0| lit=0
goto 1 3,5
expect dev=1 tilt=0 items=67:0| lit=0
goto 2 2,4
pick 2 2,5
expect dev=1 tilt=0 items=b2| lit=0
goto 2 2,2
place 2 2,3 links=- jam=gx
expect dev=3 tilt=0 items=41:0| lit=0
goto 2 10,4
expect dev=3 tilt=0 items=41:0| lit=0
goto 0 3,4
expect dev=3 tilt=0 items=41:0| lit=0
goto 0 10,1
expect dev=3 tilt=0 items=41:0| lit=0
goto 1 3,4
expect dev=3 tilt=0 items=41:0| lit=0
goto 1 10,5
expect dev=3 tilt=0 items=41:0| lit=0
