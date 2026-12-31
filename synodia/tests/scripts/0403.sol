level 4-3
steps 20
states 1451
goto 0 3,2
pick 0 3,3
expect dev=0 tilt=0 items=b0| lit=0
goto 0 5,3
expect dev=0 tilt=1 items=b0| lit=0
goto 1 4,3
mount 1 0
expect dev=0 tilt=1 items=b0| lit=0
dismount 1 6,3
expect dev=0 tilt=1 items=b0| lit=0
goto 2 4,3
mount 2 0
expect dev=0 tilt=1 items=b0| lit=0
dismount 2 6,3
expect dev=0 tilt=0 items=b0| lit=0
goto 0 6,3
expect dev=0 tilt=2 items=b0| lit=0
goto 1 7,3
expect dev=0 tilt=2 items=b0| lit=0
goto 1 10,1
expect dev=0 tilt=2 items=b0| lit=0
goto 2 7,3
expect dev=0 tilt=2 items=b0| lit=0
goto 2 10,1
expect dev=0 tilt=2 items=b0| lit=0
goto 0 7,3
expect dev=0 tilt=0 items=b0| lit=0
goto 0 9,2
place 0 9,3 links=- jam=-
expect dev=1 tilt=0 items=51:0| lit=0
goto 0 12,4
expect dev=1 tilt=0 items=51:0| lit=0
goto 1 10,2
expect dev=1 tilt=0 items=51:0| lit=0
goto 1 13,2
expect dev=1 tilt=0 items=51:0| lit=0
goto 2 10,2
expect dev=1 tilt=0 items=51:0| lit=0
goto 2 13,3
expect dev=1 tilt=0 items=51:0| lit=0
goto 0 12,3
expect dev=0 tilt=0 items=51:0| lit=0
goto 0 13,4
expect dev=0 tilt=0 items=51:0| lit=0
