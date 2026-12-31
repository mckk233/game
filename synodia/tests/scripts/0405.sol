level 4-5
steps 7
states 2129
goto 0 3,3
pick 0 3,4
expect dev=0 tilt=0 items=b0|68:0| lit=0
goto 1 3,4
pick 1 3,5
expect dev=0 tilt=0 items=b0|b1| lit=0
goto 0 1,5
goto 2 1,6
mount 2 0
expect dev=0 tilt=0 items=b0|b1| lit=0
goto 0 9,1
dismount 2 9,2
expect dev=0 tilt=0 items=b0|b1| lit=0
goto 1 1,5
goto 0 1,6
mount 0 1
expect dev=0 tilt=0 items=b0|b1| lit=0
goto 1 9,1
mount 2 0
expect dev=0 tilt=0 items=b0|b1| lit=0
goto 1 11,7
dismount 2 10,7
expect dev=0 tilt=0 items=b0|b1| lit=0
