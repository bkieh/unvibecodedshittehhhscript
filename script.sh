#!/bin/bash
# bkieh's non-ai-script
source /etc/os-release
linux_version="$PRETTY_NAME"
ID="$ID"
LOGFILE="./$(date '+%Y-%m-%d-%H:%M:%S').log"

if [ "$EUID" -ne 0 ];
then echo "NOT RUNNING AS ROOT. CANNOT (laziness) MAKE ANY REAL CHANGES."
	root=0
else
	root=1
fi


echo "PROPERTY OF BKIEH AND BKIEH ONLY." | tee $LOGFILE >/dev/null
echo " " | tee -a "$LOGFILE" > /dev/null
echo " " | tee -a "$LOGFILE" > /dev/null
echo " " | tee -a "$LOGFILE" > /dev/null

passwordPolicy () {
	if [[ -f "/etc/pam.d/common-password" ]]; then
			if grep -qE '^[^#]minlen=12([^0-9]|$)' etc/pam.d/common-password; then
				log "Minimum password length set!"
			else
				if [ root -eq 1 ]; then
					log "pam.d/common-password probably does not exist"
				else
					log "pam.d/common-password probably doesn't exist, or maybe root has something to do with it."
				fi
			fi
	fi

	




}

checkSSH () {
	local directory="/etc/ssh/sshd_config"
	if [[ -f "$directory" ]]; then
		local setValue="false"
		local checks=("LoginGraceTime" "PermitRootLogin" "Protocol" "PermitEmptyPasswords" "PasswordAuthentication" "X11Forwarding" "UsePam" "UsePrivilegeSeparation")
		local properValue=("60" "no" "2" "no" "yes" "no" "yes" "yes")
		local length=${#checks[@]}
	for ((i = 0; i < length; i++)); do
		local check=${checks[i]}
		setValue=$(awk -v k="$check" '$1 == k {print $2; exit}'  "$directory")
		if [[ -z "$setValue" ]]; then
			log "$check not set."
			if [[ $root -eq 1 ]]; then
			local confirm="n"
			read -r -p "$check set as ${setValue}. Do you want to fix? (y/n)" confirm
				if [[ "${confirm,,}" != "y" ]]; then 
					log "$check value change aborted"
					continue
				fi

				local replaceeText="$check ${properValue[i]}"
				echo $replaceeText >> "$directory"
			fi
	
		else
			if [[ "$setValue" != "${properValue[i]}" && $root -eq 1 ]]; then
				local confirm="n"
				read -r -p "$check set as ${setValue}. Do you want to fix? (y/n)" confirm
				if [[ "${confirm,,}" != "y" ]]; then 
					log "$check value change aborted"
					continue
				fi

				local replacedText="$check $setValue"
				local replaceeText="$check ${properValue[i]}"
				log "$replacedText"
				$(sed -i "s/$replacedText/$replaceeText/" $directory)




			else
				log "$check set as ${setValue}"
			fi

		fi
	done
		

		fi
}

deletePossibleBadShit() {
	dpkg -l | grep -i game


	
	

}

update() {
	log "Updating!"
	sudo apt update -y
	log "Updating!"
	sudo apt upgrade -y
	sudo apt install unattended-upgrades
	sudo dpkg-reconfigure unattended-upgrades
	log "Displaying Sources!"
	if  [ -f /etc/apt/sources.list ]; then
		logAction cat /etc/apt/sources.list
		cat /etc/apt/sources.list
		log "Edit sources at /etc/apt/sources.list"
	else
		if [ -f /etc/apt/sources.list.d/ ]; then 
			logAction cat /etc/apt/sources.list.d
			cat /etc/apt/sources.list.d
			log "Edit sources at /etc/apt/sources.list.d"
		else
			log "Source file may not exist!"
		fi
	fi

}

log() {
	echo " " | tee -a "$LOGFILE"
	echo "$*" | tee -a "$LOGFILE"
	echo " " | tee -a "$LOGFILE"
}

logAction() {

	"$@" | tee -a "$LOGFILE" >/dev/null
	echo " " | tee -a "$LOGFILE" > /dev/null
	return "${PIPESTATUS[0]}"
}

findMiscFiles() {
	local confirm="n"
	if [ $root -eq 1 ]; then 
		logAction find /home -type f \( -iname '*.mp3' -o -iname '*.mp4' \) > /dev/null
		read -r -p "Do you want to delete all misc files? (y/n) " confirm
		if [[ "${confirm,,}" != "y" ]]; then 
			log "Delete Aborted"
			return 1;
		
		fi
		logAction find /home -type f \( -iname '*.mp3' -o -iname '*.mp4' \) -print -delete > /dev/null
	else
		log "Since script is not running as root, no deletion of mp3s outside of this user!"

		logAction find /home -name "*.mp3" -o -name "*.mp4"

		log "Locations Logged!"
	fi
}

deleteUser() {
	local confirm="n"
	read -r -p "Are you sure you want to delete $1? (y/n) " confirm
	log "Confirming Deletion" > /dev/null
	if [[ "${confirm,,}" != "y" ]]; then 
		log "Delete Aborted"
		return 1;
		
	fi
	
	log ""
	log "Checking Current User"
	log ""


	if [[ "$1" == "$(logname)" ]]; then 
		 log "Not Deleting Current User"
		return 1;
	fi
	log ""
	log "Deleting User, probably."
	log ""

	if logAction sudo deluser --remove-home "$1"; then 
		 log "User $1 Deleted."
	else
		log "Command Failed."
		return 1;

	fi
}

demoteUser() {
	local confirm="n"
	read -r -p "Are you sure you want to demote $1? (y/n) " confirm
	log "Confirming Demotion" > /dev/null
	if [[ "${confirm,,}" != "y" ]]; then 
		log ""
		log "Demotion Aborted"
		log ""
		return 1;
		
	fi
	
	log ""
	log "Demoting User, probably."
	log ""

	if logAction sudo deluser "$1" sudo; then 
		log "User $1 Demoted."
	else
		log "Command Failed."
		return 1;
	fi



}

promoteUser() {
	local confirm="n"
	read -r -p "Are you sure you want to promote $1? (y/n) " confirm
	log "Confirming Promotion" > /dev/null
	if [[ "${confirm,,}" != "y" ]]; then 
		log ""
		log "Promotion Aborted"
		log ""
		return 1;
		
	fi

	log ""
	log "Promoting User, probably."
	log ""

	if logAction sudo usermod -aG sudo "$1"; then 
		log "User "$1" Promoted."
	else
		log "Command Failed."
		return 1;
	fi



}

assignGroup () {
	local confirm="n"
	local groupname=""
	read -r -p "Are you sure you want to assign a new group to $1? (y/n) " confirm
	if [[ "${confirm,,}" != "y" ]]; then 
		log ""
		log "Assignment Aborted"
		log ""
		return 1;
		
	fi

	read -r -p "Group name: " groupname

	if logAction getent group "$groupname" > /dev/null; then 
		log "Group ${groupname} is valid and exists!"
		log ""
	else
		log "Group ${groupname} does not exist!"
		log ""
		read -r -p "Do you want to create new group?" confirm
		log "Confirming New Group Creation" > /dev/null
		if [[ "${confirm,,}" != "y" ]]; then 
			log ""
			log "Group ${groupname} Creation Aborted"
			log ""
			return 1;
		fi

		if logAction sudo groupadd "$groupname"; then 
			log "Group ${groupname} Created Successfully!"
		else
			log "Unable to Create Group ${groupname} "
			return 1;
		fi
		
	fi



	

	log ""
	log "Assigning User ${groupname} Group, probably."
	log ""

	if logAction sudo usermod -aG "$groupname" "$1"; then 
		log "User $1 Given ${groupname} group."
	else
		log "Command Failed."
		return 1;
	fi



}

changePassword() {
	local confirm="n" password
	read -r -p "Are you sure you want to change password of $1? (y/n) " confirm
	if [[ "${confirm,,}" != "y" ]]; then 
		log ""
		log "Password Change Aborted"
		log ""
		return 1;
		
	fi
	if logAction sudo passwd "$1"; then 
		log "Password Changed Successfully!"
	else
		log "Password Change Failed"
		return 1;
	fi



}



printUser() {
	log ""
	log "Going Through Users"
	log ""

	local sudo_user=0 result value
			result=$(id -nG "$1")
			if  echo "$result" | grep -qwE 'sudo|wheel|admin';  then
					((sudo_user++))
				fi
				echo "$1"
				if [ $sudo_user -eq 1 ]; then
					read -r -p $'[D]elete User, De[M]ote User, [C]hange Password, [A]ssign Group.\n' value
				else
					read -r -p $'[D]elete User, [P]romote User, [C]hange Password, [A]ssign Group.\n' value
				fi
				log ""
				log "Prompting!"
				log ""
				case "${value^^}" in
					D)
						deleteUser "$1"
						if [ $? -eq 1 ]; then
							printUser "$1"
						fi
						;;
					M)
						if [ $sudo_user -eq 1 ]; then
							demoteUser "$1"
						fi
						printUser "$1"
						;;
					P)
						if [ $sudo_user -eq 0 ]; then
							promoteUser "$1"
						fi
						printUser "$1"
						;;
					C)
						changePassword "$1"
						printUser "$1"
						;;
					A)
						assignGroup "$1"
						printUser "$1"
						;;
					"")
						;;
					*)
						echo "Invalid Character!"
						printUser "$1"
						;;
				esac


}


printUsers() {
	while IFS=: read -r user _ uid _ <&3; do
		if [ $uid -ge 1000 ] && [ $uid -lt 65534 ]; then
			if [ $root -eq 1 ]; then 
				printUser "$user"
			else 
				local sudo_user=0 result value
				result=$(id -nG "$user")
				if  echo "$result" | grep -qwE 'sudo|wheel|admin' > /dev/null;  then
					((sudo_user++))
				fi

				if [ $sudo_user -eq 1 ]; then
					log "${user} is sudo"
				else 
					log "${user} is not sudo"
				fi
			fi


		fi
	done 3< /etc/passwd
}

disableGuestAccount() {

	for file in ls -l /etc/lightdm/ ; do
		echo "$file"
	done

	
	sudo echo 'allow-guest=false' >> /usr/share/lightdm/lightdm.conf.d/50-ubuntu.conf
		echo "Guest account disabled."
		echo "Restart computer/image to apply changes? (y/n)"
		read restart
		if [ $restart = "y" ]
		then
			sudo reboot		
		fi

}

hardenLinuxMint() {
	echo "Hardening Mint"
}

hardenDebian () {
	echo "Hardening Debian"

}

hardenUbuntu () {
	# This is how I want to print all the users
	echo "Hardening Ubuntu"

}

checkSSH



