level 1-3
steps 5
states 57
goto 0 5,1
expect dev=0 tilt=0 items=36:0| lit=0
goto 1 5,4
expect dev=1 tilt=0 items=36:0| lit=0
goto 2 9,2
pick 2 10,2
expect dev=1 tilt=0 items=b2| lit=0
goto 2 5,5
place 2 5,6 links=- jam=-
expect dev=3 tilt=0 items=83:0| lit=0
goto 2 11,6
expect dev=3 tilt=0 items=83:0| lit=0
