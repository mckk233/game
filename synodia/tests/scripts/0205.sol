level 2-5
steps 7
states 326
goto 0 2,2
pick 0 2,3
expect dev=0 tilt=0 items=b0|59:0| lit=0
goto 1 3,3
pick 1 3,4
expect dev=0 tilt=0 items=b0|b1| lit=0
goto 1 2,5
expect dev=0 tilt=0 items=b0|b1| lit=0
goto 0 2,5
expect dev=2 tilt=0 items=b0|b1| lit=0
goto 2 7,1
place 1 2,4 links=- jam=-
expect dev=0 tilt=0 items=b0|58:0| lit=0
place 0 2,4 links=- jam=gx
expect dev=1 tilt=0 items=58:0|58:0| lit=0
goto 2 12,4
expect dev=1 tilt=0 items=58:0|58:0| lit=0
