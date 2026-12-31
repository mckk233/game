level 6-4
steps 11
states 1617
goto 0 2,5
expect dev=5 tilt=0 items=38:0|62:0| lit=0
goto 1 2,5
expect dev=7 tilt=0 items=38:0|62:0| lit=0
goto 2 8,1
pick 2 8,2
expect dev=7 tilt=0 items=b2|62:0| lit=0
goto 2 11,2
place 2 11,3 links=- jam=-
expect dev=7 tilt=0 items=56:0|62:0| lit=0
goto 2 2,3
pick 2 2,4
expect dev=7 tilt=0 items=56:0|b2| lit=0
goto 2 11,3
place 2 12,3 links=0,3;12,4 jam=-
expect dev=15 tilt=0 items=56:0|57:0| lit=2
goto 2 8,5
expect dev=15 tilt=0 items=56:0|57:0| lit=2
goto 0 2,4
expect dev=15 tilt=0 items=56:0|57:0| lit=2
goto 0 9,5
expect dev=15 tilt=0 items=56:0|57:0| lit=2
goto 1 2,4
expect dev=15 tilt=0 items=56:0|57:0| lit=2
goto 1 7,5
expect dev=15 tilt=0 items=56:0|57:0| lit=2
