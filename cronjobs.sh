#!/bin/bash

# Select date using Zenity calender picker and store into a variable
# check to make sure date was selected

DATE=$(zenity --calendar --title="Schedule cronjob" --text="Select when to run the job.")
if [ -z "$DATE" ]; then
    zenity --error --text="No date was selected. Try again."
    exit 1
fi
WEEKDAY=$(date -d"$DATE" "+%w")

# Select time (12-hour format) with zenity using --entry with HH:MM format and store into a variable
# check to make sure a valid format was entered

TIME=$(zenity --entry --title="Schedule cronjob" --text="Enter the time to run the job. This should be in HH:MM format.")

echo "$TIME"

if [ -z "$TIME" ]; then
    zenity --error --text="No time was entered. Try again."
    exit 1
elif [[ "$TIME" != *":"* || $(("${TIME%%:*}")) -gt 13 && $(("${TIME%%:*}")) -lt 0 || $(("${TIME##*:}")) -gt 60 && $(("${TIME##*:}")) -lt 0 ]]; then
    zenity --error --text="Time entered is invalid. Try again."
    exit 1
fi


# Select AM or PM with zenity --list and check to make sure it was selected

TOD=$(zenity --list --title="Schedule cronjob" --text="Select time of day." --column="Select" "AM" "PM")
if [ -z "$TOD" ]; then
    zenity --error --text="No time of day was selected. Try again."
    exit 1
fi

# Convert 12-hour time to 24-hour time
# store the hour in a variable for hour
# store the minutes in a variable for minutes


TIME_CONVERT="$TIME"
HOUR="${TIME%%:*}"
MINUTE="${TIME##*:}"
if [[ "$TOD" == "PM" && "${TIME%%:*}" -lt 12 ]]; then
    HOUR=$(( "${TIME%%:*}" + 12 ))
    TIME_CONVERT="$HOUR:$MINUTE"
elif [[ "$TOD" == "AM" && "${TIME%%:*}" == 12 ]]; then
    TIME_CONVERT="00:$MINUTE"
fi
echo "$TIME_CONVERT"

# Select script file using zenity and store it in a variable
# check to make sure it was selected 

SCRIPT=$(zenity --file-selection --title="Schedule cronjob")
if [ -z "$SCRIPT" ]; then
    zenity --error --text="No script was selected. Try again."
    exit 1
fi

# Ask if the scheduled script needs DISPLAY and XAUTHORITY variables
# if you choose to use zenity to choose your files on the create_backup.sh you
# will need to use the display. Since the cronjob will run in the background
# you can use the DISPLAY and the XAURHORITY to display your gui
# use display="DISPLAY=:0" and xauthority="XAUTHORITY=/home/$USER/.Xauthority"
# to use your display

ENV=$(zenity --list --title="Schedule cronjob" --text="Does your job need DISPLAY and XAUTHORITY environment variables?" --column="Select" "Yes" "No")
if [ -z "$ENV" ]; then
    zenity --error --text="No environment variables were selected. Try again."
    exit 1
fi

# Select repetition schedule using Zenity --list and --column will be 
# Once a day, Once a week, Once a month, Once a year

REP=$(zenity --list --title="Schedule cronjob" --text="Select repetition schedule for your cronjob." --column="Select" "Once a day" "Once a week" "Once a month" "Once a year")
if [ -z "$REP" ]; then
    zenity --error --text="No run schedule was selected. Try again."
    exit 1
fi

# Calculate day and month for the initial run and store
# in a variable into day and variable for month

IFS="/" read -r INIT_MONTH INIT_DAY INIT_YEAR <<< "$DATE"

echo "$INIT_MONTH"
echo "$INIT_DAY"

# Use a case to define cron job schedule based on user's selection
# of the repetition selected from your Zenity list
# each selection would store in a variable the syntax for
# Every day at the selected time "$minute $hour * * *"
# Every week on the selected day of the week "$minute $hour * * $weekday"
# Every month on the selected day"$minute $hour $day * *"
# Every year on the selected date "$minute $hour $day $month *"

JOB_SCHEDULE=
case "$REP" in
    "Once a day")
        JOB_SCHEDULE="$MINUTE $HOUR * * *"
    ;;
    "Once a week")
        JOB_SCHEDULE="$MINUTE $HOUR * * $WEEKDAY"
    ;;
    "Once a month")
        JOB_SCHEDULE="$MINUTE $HOUR $INIT_DAY * *"
    ;;
    "Once a year")
        JOB_SCHEDULE="$MINUTE $HOUR $DAY $MONTH *"
    ;;
    *)
        zenity --error --text="Error generating job schedule. Try again."
        exit 1
    ;;
esac

echo "$JOB_SCHEDULE"

# Add the cron job using the variable that was created in the case and the display as well as the script

ENV_VAR=
if [ "$ENV" == "Yes" ]; then
    ENV_VAR="DISPLAY=:0 XAUTHORITY=/home/$USER/.Xauthority"
fi

JOB="$JOB_SCHEDULE $ENV_VAR $SCRIPT"
(crontab -l ; echo "$JOB")| crontab -

# Show confirmation

CRON_LASTLINE=$(crontab -l | tail -n 1)
zenity --info --title="Schedule cronjob" --text="New cronjob scheduled. $CRON_LASTLINE"

# Chase Golem - chasegolem@missouri.edu