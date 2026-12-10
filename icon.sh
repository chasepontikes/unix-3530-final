#!/bin/bash

# Use Zenity to prompt user to select the script (.sh file) to run and store in a variable

SCRIPT=$(zenity --file-selection --title="Create desktop shortcut")

# If no script is selected, exit

if [ -z "$SCRIPT" ]; then
    zenity --error --text="No script was selected. Try again."
    exit 1
fi

# Use Zenity to prompt user to select an image to use as the icon and store in a variable

IMAGE=$(zenity --file-selection --title="Select icon")

# If no image is selected, exit

if [ -z "$IMAGE" ]; then
    zenity --error --text="No image was selected. Try again."
    exit 1
fi

# Use Zenity to prompt user to enter a name for the desktop entry and store in a variable

NAME=$(zenity --entry --title="Create desktop shortcut" --text="Enter a name for the desktop entry")

# If no name is entered, use a default name

if [ -z "$NAME" ]; then
    NAME=${SCRIPT##*/}
    NAME=${NAME%%.*}
    echo $NAME
    zenity --error --text="No name was provided. Using default ($NAME)."
fi

# Define the path for the .desktop file (in the current directory) and store in a variable

DIR=$(pwd)

# Create the .desktop file using echo commands
# You can echo the content with the variables that you created
# using all the variables that were stored for path
# and zenity. The first line will be redirected >
# the following lines will be added with >>

echo "[Desktop Entry]" > "$DIR/$NAME.desktop"
echo "Name=$NAME" >> "$DIR/$NAME.desktop"
echo "Icon=$IMAGE" >> "$DIR/$NAME.desktop"
echo "Type=Application" >> "$DIR/$NAME.desktop"
echo "Exec=$SCRIPT" >> "$DIR/$NAME.desktop"

# Copy the .desktop file to the user's desktop

cp "$DIR/$NAME.desktop" "/home/$USER/Desktop/"

# Make the .desktop file executable

chmod +x "/home/$USER/Desktop/$NAME.desktop"

# Use Zenity to notify user that the .desktop file has been created and moved

zenity --info --title="Create desktop shortcut" --text="Shortcut to $SCRIPT has been created on your desktop."

# Chase Golem - chasegolem@missouri.edu