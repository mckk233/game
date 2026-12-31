level 8-4
steps 6
states 659
goto 0 2,6
expect dev=1 tilt=0 items=47:0|84:0| lit=0
pick 1 2,3
expect dev=1 tilt=0 items=b1|84:0| lit=0
goto 1 1,4
goto 2 1,5
mount 2 1
expect dev=1 tilt=0 items=b1|84:0| lit=0
goto 1 3,4
swap 1
expect dev=1 tilt=0 items=b1|63:0| lit=0
goto 1 9,1
dismount 2 10,1
expect dev=1 tilt=0 items=b1|63:0| lit=0
goto 2 11,2
expect dev=1 tilt=0 items=b1|63:0| lit=0
