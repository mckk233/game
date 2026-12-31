level 4-2
steps 15
states 3161
goto 0 5,2
expect dev=0 tilt=1 items=54:0| lit=0
goto 1 2,3
pick 1 2,4
expect dev=0 tilt=1 items=b1| lit=0
goto 1 4,4
place 1 5,4 links=- jam=-
expect dev=0 tilt=0 items=57:0| lit=0
goto 1 5,4
expect dev=0 tilt=2 items=57:0| lit=0
goto 2 5,2
expect dev=0 tilt=0 items=57:0| lit=0
goto 1 6,4
expect dev=0 tilt=1 items=57:0| lit=0
pick 1 5,4
expect dev=0 tilt=1 items=b1| lit=0
goto 1 9,1
place 1 9,2 links=- jam=-
expect dev=1 tilt=1 items=35:0| lit=0
goto 1 5,2
expect dev=1 tilt=1 items=35:0| lit=0
goto 0 4,2
expect dev=1 tilt=1 items=35:0| lit=0
goto 0 3,7
expect dev=1 tilt=1 items=35:0| lit=0
goto 1 4,2
expect dev=1 tilt=1 items=35:0| lit=0
goto 1 4,7
expect dev=1 tilt=1 items=35:0| lit=0
goto 2 4,2
expect dev=1 tilt=0 items=35:0| lit=0
goto 2 5,7
expect dev=1 tilt=0 items=35:0| lit=0
