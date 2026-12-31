level 3-4
steps 7
states 826
goto 0 2,7
expect dev=3 tilt=0 items=84:0|97:0| lit=10
goto 1 4,7
expect dev=11 tilt=0 items=84:0|97:0| lit=10
goto 2 2,4
pick 2 2,5
expect dev=11 tilt=0 items=84:0|b2| lit=10
goto 2 12,2
goto 1 4,6
expect dev=3 tilt=0 items=84:0|b2| lit=10
goto 2 12,3
place 2 12,4 links=0,6;8,4 jam=-
expect dev=3 tilt=0 items=84:0|88:0| lit=2
goto 1 4,7
expect dev=15 tilt=0 items=84:0|88:0| lit=2
goto 2 7,8
expect dev=15 tilt=0 items=84:0|88:0| lit=2
