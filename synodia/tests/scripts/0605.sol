level 6-5
steps 16
states 1789
goto 0 2,6
expect dev=2 tilt=0 items=77:0| lit=0
goto 1 2,6
expect dev=3 tilt=0 items=77:0| lit=0
goto 2 2,4
pick 2 2,5
expect dev=3 tilt=0 items=b2| lit=0
goto 2 3,3
place 2 3,4 links=- jam=-
expect dev=3 tilt=0 items=70:0| lit=0
goto 2 3,4
expect dev=3 tilt=0 items=70:0| lit=0
goto 2 12,2
expect dev=3 tilt=0 items=70:0| lit=0
goto 0 2,5
expect dev=3 tilt=0 items=70:0| lit=0
goto 0 3,4
expect dev=3 tilt=0 items=70:0| lit=0
goto 0 10,6
expect dev=7 tilt=0 items=70:0| lit=0
goto 1 2,5
expect dev=7 tilt=0 items=70:0| lit=0
goto 1 3,4
expect dev=7 tilt=0 items=70:0| lit=0
goto 2 12,1
expect dev=6 tilt=0 items=70:0| lit=0
goto 1 8,9
goto 2 7,9
goto 0 10,5
expect dev=2 tilt=0 items=70:0| lit=0
pick 0 10,4
expect dev=2 tilt=0 items=b0| lit=0
place 0 10,6 links=- jam=-
expect dev=6 tilt=0 items=100:0| lit=0
goto 0 9,9
expect dev=6 tilt=0 items=100:0| lit=0
