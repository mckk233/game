level 4-1
steps 7
states 138
goto 0 3,3
pick 0 3,4
expect dev=0 tilt=0 items=b0| lit=0
goto 0 1,5
goto 1 1,6
mount 1 0
expect dev=0 tilt=0 items=b0| lit=0
goto 0 6,1
dismount 1 7,1
expect dev=0 tilt=0 items=b0| lit=0
goto 0 1,5
goto 2 1,6
mount 2 0
expect dev=0 tilt=0 items=b0| lit=0
goto 1 10,1
expect dev=1 tilt=0 items=b0| lit=0
goto 0 10,4
dismount 2 11,4
expect dev=1 tilt=0 items=b0| lit=0
goto 2 12,5
expect dev=1 tilt=0 items=b0| lit=0
