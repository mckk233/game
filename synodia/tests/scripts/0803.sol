level 8-3
steps 9
states 41830
goto 0 2,6
expect dev=1 tilt=0 items=67:0|69:0| lit=0
goto 1 2,6
expect dev=1 tilt=0 items=67:0|69:0| lit=0
goto 2 3,3
pick 2 3,4
expect dev=1 tilt=0 items=b2|69:0| lit=0
goto 2 6,1
place 2 5,1 links=5,0;0,2 jam=-
expect dev=3 tilt=0 items=21:0|69:0| lit=1
goto 2 5,3
pick 2 5,4
expect dev=3 tilt=0 items=21:0|b2| lit=1
goto 2 2,2
place 2 2,3 links=0,2;15,3;5,7 jam=-
expect dev=3 tilt=0 items=21:0|50:0| lit=1
goto 2 5,6
expect dev=15 tilt=0 items=21:0|50:0| lit=9
goto 0 2,7
expect dev=15 tilt=0 items=21:0|50:0| lit=9
goto 0 3,8
expect dev=15 tilt=0 items=21:0|50:0| lit=9
