level 5-1
steps 8
states 965
goto 0 2,6
expect dev=1 tilt=0 items=41:0| lit=0
goto 1 2,4
swap 1
expect dev=1 tilt=0 items=46:0| lit=0
goto 2 2,3
pick 2 2,4
expect dev=1 tilt=0 items=b2| lit=0
goto 2 4,6
expect dev=1 tilt=0 items=b2| lit=0
goto 1 7,2
expect dev=3 tilt=0 items=b2| lit=0
goto 2 5,6
expect dev=1 tilt=0 items=b2| lit=0
place 2 4,6 links=- jam=-
expect dev=3 tilt=0 items=70:0| lit=0
goto 2 9,6
expect dev=3 tilt=0 items=70:0| lit=0
