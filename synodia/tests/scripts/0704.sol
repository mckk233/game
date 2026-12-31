level 7-4
steps 13
states 1410
goto 0 1,1
expect dev=0 tilt=0 items=50:0| lit=0
goto 1 1,4
expect dev=0 tilt=0 items=50:0| lit=0
goto 2 2,2
pick 2 2,3
expect dev=0 tilt=0 items=b2| lit=0
goto 2 5,3
expect dev=1 tilt=0 items=b2| lit=0
place 2 6,3 links=- jam=-
expect dev=1 tilt=0 items=54:0| lit=0
goto 0 2,1
expect dev=1 tilt=0 items=54:0| lit=0
goto 2 5,2
expect dev=1 tilt=0 items=54:0| lit=0
goto 1 1,3
expect dev=1 tilt=0 items=54:0| lit=0
goto 1 7,1
goto 2 7,1
goto 0 7,3
pick 0 6,3
expect dev=0 tilt=0 items=b0| lit=0
goto 0 8,3
place 0 8,4 links=- jam=-
expect dev=2 tilt=0 items=72:0| lit=0
goto 0 13,3
expect dev=2 tilt=0 items=72:0| lit=0
goto 1 13,2
expect dev=2 tilt=0 items=72:0| lit=0
goto 2 13,4
expect dev=2 tilt=0 items=72:0| lit=0
