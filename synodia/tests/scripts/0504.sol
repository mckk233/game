level 5-4
steps 15
states 993939
goto 0 1,2
pick 0 1,3
expect dev=3 tilt=0 items=b0|61:0|65:0| lit=0
goto 0 4,4
expect dev=3 tilt=0 items=b0|61:0|65:0| lit=0
goto 1 6,4
swap 1
expect dev=3 tilt=0 items=b0|61:0|65:0| lit=0
goto 1 1,3
pick 1 1,4
expect dev=3 tilt=0 items=b0|61:0|b1| lit=0
goto 1 4,4
expect dev=3 tilt=0 items=b0|61:0|b1| lit=0
goto 0 9,4
expect dev=3 tilt=0 items=b0|61:0|b1| lit=0
pick 2 13,3
expect dev=3 tilt=0 items=b0|b2|b1| lit=0
goto 2 11,4
swap 2
expect dev=3 tilt=0 items=b0|b2|b1| lit=0
goto 2 6,4
swap 2
expect dev=3 tilt=0 items=b0|b2|b1| lit=0
goto 2 2,1
place 2 1,1 links=- jam=gx
expect dev=7 tilt=0 items=b0|17:0|b1| lit=0
goto 2 3,7
expect dev=7 tilt=0 items=b0|17:0|b1| lit=0
goto 1 9,4
place 1 9,5 links=- jam=-
expect dev=15 tilt=0 items=b0|17:0|89:0| lit=0
goto 1 8,7
expect dev=15 tilt=0 items=b0|17:0|89:0| lit=0
goto 0 14,4
place 0 14,5 links=- jam=-
expect dev=31 tilt=0 items=94:0|17:0|89:0| lit=0
goto 0 13,7
expect dev=31 tilt=0 items=94:0|17:0|89:0| lit=0
