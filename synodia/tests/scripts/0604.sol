level 6-4
steps 7
states 8531
goto 0 2,3
pick 0 2,4
expect dev=1 tilt=0 items=b0|83:0| lit=0
goto 2 10,5
expect dev=3 tilt=0 items=b0|83:0| lit=0
goto 0 5,2
place 0 5,3 links=12,1;0,3 jam=-
expect dev=7 tilt=0 items=50:0|83:0| lit=1
goto 0 10,7
goto 1 9,7
goto 2 10,4
expect dev=1 tilt=0 items=50:0|83:0| lit=0
goto 2 8,4
pick 2 8,5
expect dev=1 tilt=0 items=50:0|b2| lit=0
goto 2 10,4
place 2 10,5 links=- jam=-
expect dev=7 tilt=0 items=50:0|85:0| lit=1
goto 2 11,7
expect dev=7 tilt=0 items=50:0|85:0| lit=1
