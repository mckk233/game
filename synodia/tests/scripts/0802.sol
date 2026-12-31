level 8-2
steps 7
states 101
goto 0 3,7
expect dev=7 tilt=0 items=55:0|62:0| lit=2
goto 1 2,3
pick 1 2,4
expect dev=7 tilt=0 items=55:0|b1| lit=2
goto 2 1,7
goto 1 2,1
place 1 1,1 links=- jam=e2
expect dev=33 tilt=0 items=55:0|16:0| lit=1
goto 2 1,10
goto 1 1,1
pick 1 1,1
expect dev=7 tilt=0 items=55:0|b1| lit=2
goto 1 2,1
place 1 1,1 links=- jam=e1
expect dev=10 tilt=0 items=55:0|16:0| lit=4
goto 2 3,10
expect dev=26 tilt=0 items=55:0|16:0| lit=4
goto 1 11,8
expect dev=26 tilt=0 items=55:0|16:0| lit=4
