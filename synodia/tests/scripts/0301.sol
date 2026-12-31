level 3-1
steps 7
states 2061
goto 0 2,6
expect dev=3 tilt=0 items=70:0|72:0| lit=0
goto 1 4,6
expect dev=7 tilt=0 items=70:0|72:0| lit=0
goto 2 2,3
pick 2 2,4
expect dev=7 tilt=0 items=b2|72:0| lit=0
goto 2 3,1
place 2 2,1 links=0,2 jam=-
expect dev=7 tilt=0 items=19:0|72:0| lit=0
goto 2 4,3
pick 2 4,4
expect dev=7 tilt=0 items=19:0|b2| lit=0
goto 2 12,3
place 2 12,4 links=14,7;2,1 jam=-
expect dev=15 tilt=0 items=19:0|80:0| lit=2
goto 2 3,8
expect dev=15 tilt=0 items=19:0|80:0| lit=2
