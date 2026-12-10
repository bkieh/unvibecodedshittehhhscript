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

confirm () {
	local prompt="$1"
	local exitMsg="$2"
	local confirm="n"
	read -r -p "$prompt (y/n) " confirm
				if [[ "${confirm,,}" != "y" ]]; then 
					log "$exitMsg"
					return 1
				fi
				return 0

}

checkSSH () {
	local directory="/etc/ssh/sshd_config"
	if [[ -f "$directory" ]]; then
		local setValue="false"
		local checks=("LoginGraceTime" "PermitRootLogin" "PermitEmptyPasswords" "PasswordAuthentication" "X11Forwarding" "UsePam")
		local properValue=("60" "no" "no" "yes" "no" "yes")
		local length=${#checks[@]}
	for ((i = 0; i < length; i++)); do
		local check=${checks[i]}
		setValue=$(awk -v k="$check" '$1 == k {print $2; exit}'  "$directory")
		if [[ -z "$setValue" ]]; then
			log "$check not set."
			if [[ $root -eq 1 ]]; then
			local confirm="n"
			if confirm "$check not set. Do you want to fix?" "Did not set $check!"; then 
				local replaceeText="$check ${properValue[i]}"
				echo $replaceeText >> "$directory"
			fi

			fi
	
		else
			if [[ "$setValue" != "${properValue[i]}" && $root -eq 1 ]]; then
				if confirm "$check set as ${setValue}. Do you want to fix?" "Did not set $check!" ; then
					local replacedText="$check $setValue"
					local replaceeText="$check ${properValue[i]}"
					log "$replacedText"
					$(sed -i "s/$replacedText/$replaceeText/" $directory)
				fi




			else
				log "$check set as ${setValue}"
			fi

		fi
	done
		

		fi
}

enableUFW() {
	if ! command -v ufw >/dev/null; then
		if ! confirm "Do you want UFW installed?" "UFW installation aborted."; then
			return 1;
		fi
		sudo apt-get install -y ufw 2>&1
		
	fi
	log "enabling UFW"
	sudo ufw --force enable 2>&1


}

deletePossibleBadShit() {


	local possiblePKGStuff=("AisleRiot" "Apache2" "netcat" "wireshark" "vsftpd" "ftp|tftpd" "x11vnc|tightvncserver" "nfs-kernel-server" "snmp" "postfix|sendmail" "xinetd")

	local actualPKGStuff=()

	for package in "${possiblePKGStuff[@]}"; do
		if dpkg -l | grep -E -i "$package"; then 
			actualPKGStuff+=("$package")
		fi

	done
	
	for package in "${actualPKGStuff[@]}"; do
		local PID=""
		if [[ $root -eq 1 ]]; then
			if ! confirm "do You want to delete $package?" "Deletion aborted"; then
				continue;
			fi
			case "$package" in
				postfix|sendmail)
					apt-get autoremove -y --purge postfix sendmail
					;;
				ftp|tftpd)
					PID = `pgrep vsftpd`
					sed -i 's/^/#/' /etc/vsftpd.conf
					kill $PID
					apt-get autoremove -y --purge vsftpd ftp
					;;
				x11vnc|tightvncserver)
					apt-get autoremove -y --purge x11vnc tightvncserver 
					;;
				*)
					sudo apt-get autoremove -y --purge "$package"
					;;
				esac



		else
			echo "done"
		fi

	done

	
	


	
	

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
	if [ $root -eq 1 ]; then 
		
		if ! confirm "Do you want to delete all misc files? " "Delete Aborted"; then
					return 1;
		fi
		mapfile -d $'\0' miscFiles < <(find /home -name "*.mp3" -o -name "*.mp4" -o -name "*.flac" -o -name "*.wav" -print0)
		for file in "${miscFiles[@]}"; do
			if ! confirm "Do you want to delete ${file}? " "Did not delete ${file}"; then
				continue
			else 
				sudo rm "$file"
			fi
		done

		
	else
		log "Since script is not running as root, no detection of mp3s outside of this user!"

		logAction find /home -name "*.mp3" -o -name "*.mp4" 2> /dev/null

		log "Locations Logged!"
	fi
}

sysEdit () {
	##Disables IPv6
	sed -i '$a net.ipv6.conf.all.disable_ipv6 = 1' /etc/sysctl.conf 
	sed -i '$a net.ipv6.conf.default.disable_ipv6 = 1' /etc/sysctl.conf
	sed -i '$a net.ipv6.conf.lo.disable_ipv6 = 1' /etc/sysctl.conf 

	##Disables IP Spoofing
	sed -i '$a net.ipv4.conf.all.rp_filter=1' /etc/sysctl.conf

	##Disables IP source routing
	sed -i '$a net.ipv4.conf.all.accept_source_route=0' /etc/sysctl.conf

	##SYN Flood Protection
	sed -i '$a net.ipv4.tcp_max_syn_backlog = 2048' /etc/sysctl.conf
	sed -i '$a net.ipv4.tcp_synack_retries = 2' /etc/sysctl.conf
	sed -i '$a net.ipv4.tcp_syn_retries = 5' /etc/sysctl.conf
	sed -i '$a net.ipv4.tcp_syncookies=1' /etc/sysctl.conf

	##IP redirecting is disallowed
	sed -i '$a net.ipv4.ip_foward=0' /etc/sysctl.conf
	sed -i '$a net.ipv4.conf.all.send_redirects=0' /etc/sysctl.conf
	sed -i '$a net.ipv4.conf.default.send_redirects=0' /etc/sysctl.conf

	sysctl -p
	pause

	## Taken from @ponkio!


}

secureShadow() {
echo "$LogTime uss: [$UserName]# Securing /etc/shadow..." >> output.log
	chmod 640 /etc/shadow

	ls -l /etc/shadow
	pause
}

deleteUser() {
	local user=$1
	log "Confirming Deletion" > /dev/null
	if ! confirm "Are you sure you want to delete $user" "Did not delete $user!" ; then
		return 1;
	fi
	
	log ""
	log "Checking Current User"
	log ""


	if [[ "$user" == "$(logname)" ]]; then 
		 log "Not Deleting Current User"
		return 1;
	fi
	log ""
	log "Deleting User, probably."
	log ""

	if logAction sudo deluser --remove-home "$user"; then 
		 log "User $user Deleted."
	else
		log "Command Failed."
		return 1;

	fi
	
	
}



demoteUser() {
	local user=$1
	if ! confirm "Are you sure you want to demote $user?" "Demotion Aborted!"; then
		return 1;
	fi
	log ""
	log "Demoting User, probably."
	log ""

	if logAction sudo deluser "$user" sudo; then 
		log "User $user Demoted."
	else
		log "Command Failed."
		return 1;
	fi
	



}

promoteUser() {
	local user=$1
	log "Confirming Promotion" > /dev/null
	if ! confirm "Are you sure you want to promote $user?" "Promotion Aborted!"; then
		return 1
	fi
	
	log ""
	log "Promoting User, probably."
	log ""

	if logAction sudo usermod -aG sudo "$user"; then 
		log "User $user Promoted."
	else
		log "Command Failed."
		return 1;
	fi




}

assignGroup () {
	local groupname=""
	local user=$1
	log "Confirming Group Assignment!" > /dev/null
	if ! confirm "Are you sure you want to assign a group to $user?" "Assignment Aborted!"; then
		return 1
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
	local user=$1

	if ! confirm "Are you sure you want to change passwd of $user?" "Password Change Aborted!"; then
		return 1
	fi
	
	if logAction sudo passwd "$user"; then 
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
	findMiscFiles

}

deletePossibleBadShit




