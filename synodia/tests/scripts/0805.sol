level 8-5
steps 25
states 586895
goto 0 1,3
expect dev=2 tilt=0 items=17:0|30:0|35:0|37:0| lit=0
goto 1 4,2
pick 1 4,3
expect dev=2 tilt=0 items=17:0|30:0|35:0|b1| lit=0
goto 1 2,4
place 1 2,5 links=0,4;10,5 jam=-
expect dev=2 tilt=1 items=17:0|30:0|35:0|57:0| lit=2
goto 1 2,2
pick 1 2,3
expect dev=2 tilt=1 items=17:0|30:0|b1|57:0| lit=2
goto 1 3,6
place 1 2,6 links=- jam=-
expect dev=2 tilt=0 items=17:0|30:0|68:0|57:0| lit=2
goto 0 1,2
expect dev=0 tilt=0 items=17:0|30:0|68:0|57:0| lit=0
goto 0 3,6
pick 0 2,6
expect dev=0 tilt=1 items=17:0|30:0|b0|57:0| lit=0
goto 0 2,1
place 0 1,1 links=- jam=gx
expect dev=1 tilt=1 items=17:0|30:0|12:0|57:0| lit=0
goto 0 6,2
pick 0 6,1
expect dev=1 tilt=1 items=b0|30:0|12:0|57:0| lit=0
goto 0 1,1
goto 1 1,1
pick 1 1,1
expect dev=0 tilt=1 items=b0|30:0|b1|57:0| lit=0
goto 0 3,6
place 0 2,6 links=- jam=-
expect dev=0 tilt=0 items=68:0|30:0|b1|57:0| lit=0
goto 1 3,6
place 1 2,6 links=- jam=-
expect dev=0 tilt=2 items=68:0|30:0|68:0|57:0| lit=0
goto 0 1,3
expect dev=2 tilt=2 items=68:0|30:0|68:0|57:0| lit=2
goto 1 3,3
expect dev=6 tilt=2 items=68:0|30:0|68:0|57:0| lit=2
goto 2 9,2
pick 2 8,2
expect dev=6 tilt=2 items=68:0|b2|68:0|57:0| lit=2
goto 2 1,1
goto 0 1,2
expect dev=0 tilt=2 items=68:0|b2|68:0|57:0| lit=0
goto 0 3,5
pick 0 2,5
expect dev=0 tilt=2 items=68:0|b2|68:0|b0| lit=0
goto 2 3,5
place 2 2,5 links=- jam=-
expect dev=0 tilt=2 items=68:0|57:0|68:0|b0| lit=0
goto 2 3,6
pick 2 2,6
expect dev=0 tilt=0 items=68:0|57:0|b2|b0| lit=0
goto 2 3,5
place 2 2,5 links=- jam=-
expect dev=0 tilt=1 items=68:0|57:0|57:0|b0| lit=0
goto 0 3,6
place 0 2,6 links=- jam=-
expect dev=8 tilt=0 items=68:0|57:0|57:0|68:0| lit=0
goto 0 3,8
expect dev=8 tilt=0 items=68:0|57:0|57:0|68:0| lit=0
goto 2 4,8
expect dev=8 tilt=0 items=68:0|57:0|57:0|68:0| lit=0
goto 1 3,2
expect dev=8 tilt=0 items=68:0|57:0|57:0|68:0| lit=0
goto 1 2,8
expect dev=8 tilt=0 items=68:0|57:0|57:0|68:0| lit=0
