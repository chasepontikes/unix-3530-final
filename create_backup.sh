#!/bin/bash

# Select a source directory or
Source=$(zenity --file-selection --directory --title="Select source folder") || exit 1
# Use Zenity to select a source directory


# Select the destination folder
destination=$(zenity --file-selection --directory --title="Select destination folder") || exit 1
# Use Zenity to select the destination folder


# If using Zeinty check if the user canceled the dialog


# Create a tarball of the source folder and backup
tar -czf "$destination/backup.tar.gz" "$Source"



# If using Zenity display the success or failure of the backup
if [ $? -eq 0 ]; then
    zenity --info --text="Backup successful"
else 
    zenity --error --text="Backup failed"
fi
