level 6-3
steps 17
states 2062
goto 0 2,2
pick 0 2,3
expect dev=2 tilt=0 items=b0|39:0| lit=0
goto 1 3,2
pick 1 3,3
expect dev=2 tilt=0 items=b0|b1| lit=0
goto 0 4,2
place 0 4,3 links=- jam=-
expect dev=2 tilt=0 items=40:0|b1| lit=0
goto 1 4,3
place 1 5,3 links=- jam=-
expect dev=2 tilt=0 items=40:0|41:0| lit=0
goto 1 1,1
pick 0 4,3
expect dev=2 tilt=0 items=b0|41:0| lit=0
goto 0 5,3
place 0 6,3 links=- jam=-
expect dev=2 tilt=0 items=42:0|41:0| lit=0
goto 0 6,4
expect dev=2 tilt=0 items=42:0|41:0| lit=0
goto 1 4,3
pick 1 5,3
expect dev=2 tilt=0 items=42:0|b1| lit=0
goto 1 6,3
place 1 7,3 links=- jam=-
expect dev=2 tilt=0 items=42:0|43:0| lit=0
goto 1 5,3
pick 1 6,3
expect dev=2 tilt=0 items=b1|43:0| lit=0
goto 1 7,3
place 1 8,3 links=- jam=-
expect dev=2 tilt=0 items=44:0|43:0| lit=0
goto 1 8,2
expect dev=3 tilt=0 items=44:0|43:0| lit=0
goto 2 6,3
pick 2 7,3
expect dev=3 tilt=0 items=44:0|b2| lit=0
goto 2 8,3
place 2 9,3 links=- jam=-
expect dev=3 tilt=0 items=44:0|45:0| lit=0
goto 2 7,3
pick 2 8,3
expect dev=3 tilt=0 items=b2|45:0| lit=0
goto 2 9,3
place 2 10,3 links=- jam=-
expect dev=3 tilt=0 items=46:0|45:0| lit=0
goto 2 10,1
expect dev=3 tilt=0 items=46:0|45:0| lit=0
