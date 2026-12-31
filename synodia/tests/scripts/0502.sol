level 5-2
steps 8
states 189
goto 0 2,6
expect dev=0 tilt=0 items=41:0| lit=0
goto 1 4,6
expect dev=1 tilt=0 items=41:0| lit=0
goto 2 2,2
pick 2 2,3
expect dev=1 tilt=0 items=b2| lit=0
goto 2 3,4
place 2 3,5 links=- jam=-
expect dev=1 tilt=0 items=68:0| lit=0
goto 2 10,3
swap 2
expect dev=1 tilt=0 items=49:0| lit=0
goto 2 9,3
pick 2 10,3
expect dev=1 tilt=0 items=b2| lit=0
goto 2 8,1
place 2 7,1 links=- jam=gx
expect dev=3 tilt=0 items=20:0| lit=0
goto 2 8,7
expect dev=3 tilt=0 items=20:0| lit=0
