level 8-1
steps 17
states 33457
goto 0 4,6
expect dev=1 tilt=0 items=62:0|64:0| lit=0
goto 1 2,3
pick 1 2,4
expect dev=1 tilt=0 items=b1|64:0| lit=0
goto 2 4,3
pick 2 4,4
expect dev=1 tilt=0 items=b1|b2| lit=0
goto 1 1,2
place 1 1,3 links=- jam=-
expect dev=1 tilt=0 items=46:1|b2| lit=0
pick 1 1,3
expect dev=1 tilt=0 items=b1|b2| lit=0
goto 1 5,3
place 1 6,3 links=- jam=-
expect dev=1 tilt=0 items=51:1|b2| lit=0
goto 2 4,1
place 2 4,2 links=5,0;6,3 jam=-
expect dev=5 tilt=0 items=51:1|34:0| lit=1
goto 1 7,3
pick 1 6,3
expect dev=1 tilt=0 items=b1|34:0| lit=0
pick 2 4,2
expect dev=1 tilt=0 items=b1|b2| lit=0
goto 1 11,2
place 1 11,3 links=- jam=-
expect dev=1 tilt=0 items=56:1|b2| lit=0
goto 2 3,2
place 2 3,3 links=5,0;11,3 jam=-
expect dev=5 tilt=0 items=56:1|48:0| lit=1
goto 1 2,6
expect dev=3 tilt=0 items=56:2|48:0| lit=0
pick 2 3,3
expect dev=3 tilt=0 items=56:2|b2| lit=0
goto 2 2,2
place 2 2,3 links=5,7;11,3 jam=-
expect dev=11 tilt=0 items=56:2|47:0| lit=2
goto 2 2,6
expect dev=11 tilt=0 items=56:2|47:0| lit=2
goto 1 2,7
expect dev=11 tilt=0 items=56:2|47:0| lit=2
goto 1 3,8
expect dev=11 tilt=0 items=56:2|47:0| lit=2
