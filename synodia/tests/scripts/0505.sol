level 5-5
steps 8
states 3274
goto 0 2,6
expect dev=3 tilt=0 items=74:0|83:0| lit=0
goto 1 4,6
expect dev=7 tilt=0 items=74:0|83:0| lit=0
goto 2 2,3
pick 2 2,4
expect dev=7 tilt=0 items=b2|83:0| lit=0
goto 2 6,3
place 2 6,4 links=5,1;17,4 jam=-
expect dev=7 tilt=0 items=78:0|83:0| lit=2
goto 2 6,4
swap 2
expect dev=7 tilt=0 items=83:0|78:0| lit=2
goto 0 2,7
expect dev=11 tilt=0 items=83:0|78:0| lit=2
goto 1 4,5
expect dev=11 tilt=0 items=83:0|78:0| lit=2
goto 1 8,8
expect dev=11 tilt=0 items=83:0|78:0| lit=2
