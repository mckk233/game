level 3-2
steps 7
states 28881
goto 0 7,9
expect dev=3 tilt=0 items=115:0|117:0| lit=0
goto 1 9,9
expect dev=7 tilt=0 items=115:0|117:0| lit=0
goto 2 9,7
pick 2 10,7
expect dev=7 tilt=0 items=b2|117:0| lit=0
goto 2 9,1
place 2 8,1 links=4,4;14,4 jam=-
expect dev=7 tilt=0 items=23:0|117:0| lit=4
goto 2 11,7
pick 2 12,7
expect dev=7 tilt=0 items=23:0|b2| lit=4
goto 2 1,3
place 2 1,4 links=4,2;4,6 jam=-
expect dev=15 tilt=0 items=23:0|61:0| lit=12
goto 2 13,10
expect dev=15 tilt=0 items=23:0|61:0| lit=12
