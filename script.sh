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

writeLine () {
	local file="$1"
	local key="$2"
	local line="$3"

	if grep -E "$key" $file | grep -qv "#"; then
		sed -i -E "/^[^#]/s/.*$key.*/$line/" "$file"

	else
		echo $line >> $file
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

theFightAgainstPolicy() {
	cp -pn /etc/pam.d/common-auth /etc/pam.d/common-auth.bak
	cp -pn /etc/pam.d/common-password /etc/pam.d/common-password.bak

	if confirm "Do you want to write into login.defs?" "Write Aborted."; then
	writeLine "/etc/login.defs" "PASS_MIN_DAYS" "PASS_MIN_DAYS\t7"
	nano /etc/login.defs
	fi

	if  confirm "Do you want to edit /etc/pam.d/common-password?" "Write aborted!"; then
	if [[ -f "/etc/pam.d/common-password" ]]; then
		if ! grep -qE "password[[:space:]]*requisite[[:space:]]*pam_pwquality.so" /etc/pam.d/common-password; then
			echo "password		requisite		 pam_pwquality.so	 retry=3	 minlen=12" >> /etc/pam.d/common-password
		else
			sed -i "s/password[[:space:]]*requisite[[:space:]]*pam_pwquality.so.*/\tpassword\trequisite\\tpassword\trequisite.\tpassword\trequisite\tpam_pwquality.so\tretry=3\tminlen=12/" test.txt
		fi
		nano /etc/pam.d/common-password


	else
		apt install libpam-pwquality -y
	fi
	fi
	
	if confirm "Do you want to create faillock?" "Faillock creation aborted."; then
	local faillock="/usr/share/pam-configs/faillock"
	if ! [[ -f "$faillock" ]]; then
		touch "$faillock"
		echo "Name: Lockout on failed logins" >> "$faillock"
		echo "Default: no" >> "$faillock"
		echo "Priority: 0" >> "$faillock"
		echo "Auth-Type: Primary" >> "$faillock"
		echo "Auth:" >> "$faillock"
		echo "	[default=die]		pam_faillock.so authfail" >> "$faillock"
	fi
		
	local faillock_reset="/usr/share/pam-configs/faillock_reset"
	if ! [[ -f "$faillock_reset" ]]; then
		touch "$faillock_reset"
		echo "Name: Reset lockout on success" >> "$faillock_reset" 	
		echo "Default: no" >> "$faillock_reset" 
		echo "Priority: 0" >> "$faillock_reset"
		echo "Auth-Type: Additional" >> "$faillock_reset" 
		echo "Auth:" >> "$faillock_reset" 
		echo "	required	pam_faillock.so authsucc" >> "$faillock_reset"



	fi
	local faillock_notify="/usr/share/pam-configs/faillock_notify"
	if ! [[ -f "$faillock_notify" ]]; then
		touch "$faillock_notify"
		echo "Name: Notify on account lockout" >> "$faillock_notify"
		echo "Default: no" >> "$faillock_notify"
		echo "Priority: 1024" >> "$faillock_notify" 
		echo "Auth-Type: Primary" >> "$faillock_notify" 
		echo "Auth:" >> "$faillock_notify" 
		echo "	required		pam_faillock.so preauth" >> "$faillock_notify" 

	fi
		 
	pam-auth-update --enable faillock faillock_notify faillock_reset
	if confirm "Do you want to edit common-auth?" "Write cancelled."; then
	if [[ -f "/etc/pam.d/common-auth" ]]; then
		sed -i -E 's/[[:space:]]+nullok(_secure)?//g' /etc/pam.d/common-auth

	fi
	fi
fi



	

	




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


	local possiblePKGStuff=("aisleriot" "apache2" "netcat" "wireshark" "vsftpd" "ftp" "tftpd" "x11vnc" "tightvncserver" "nfs-kernel-server" "snmp" "postfix" "sendmail" "xinetd" "ncat" "nmap" "zenmap" "john" "hydra" "metasploit-framework" "tshark" "aircrack-ng" "nikto" "sqlmap" "hashcat" "medusa" "ophcrack" "kismet" "ettercap" "tcpdump" "dsniff" "fcrackzip")

	local actualPKGStuff=()

	for package in "${possiblePKGStuff[@]}"; do
		if dpkg -l | grep -i "$package"; then 
			actualPKGStuff+=("$package")
		fi

	done
	
	for package in "${actualPKGStuff[@]}"; do
		local PID=""
		if [[ $root -eq 1 ]]; then
			if ! confirm "do You want to delete $package?" "Deletion aborted"; then
				continue;
			fi
			apt-get autoremove -y --purge "$package"



		else
			echo "done"
		fi

	done

	



		


	
	

}

checkCronTabs() {
if ! confirm "Do you want to enter crontab and check for netcat backdoors? (usually has nc in the name)" "Crontab aborted."; then
	return 1
fi
	local user out sysprog

		if [ $root -eq 1 ]; then 
			while IFS=: read -r user _ uid _ <&3; do
				out=$(crontab -l -u "$user" 2>/dev/null)
				log "crontab for $user"
				printf '%s\n' "$out" | tee -a "$LOGFILE"
			done 3< /etc/passwd
			
		else 
				out = $(crontab -l -u "$user")
				log "crontab for $user"
				printf '%s\n' "$out" | tee -a "$LOGFILE"
				log "Can only do self because no root!"
		fi

			log "System cron entries: "
			for sysprog in /etc/crontab /etc/cron.d*; do
				[[ -f "$sysprog" ]] || continue
				log "== $sysprog"
				grep -vE '^[[:space:]]*(#|$)' "$f" | tee -a "$LOGFILE"
			done

			log "Suspicious patterns:"
			grep -rEn '(^|[^[:alnum:]])(nc|ncat|netcat|socat)([^[:alnum:]]|$)|/dev/tcp|mkfifo|bash -i' \
				/etc/crontab /etc/cron.d /etc/cron.hourly /etc/cron.daily /etc/cron.weekly /etc/cron.monthly /var/spool/cron \
				2>/dev/null | tee -a "$LOGFILE"


	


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
	[[ $root -eq 1 ]] || { log "Not root, skipping systemctl config."; return 1; }
	cp -pn /etc/sysctl.conf sysctl.conf.bak

	local settings=(
		"net.ipv6.conf.all.disable_ipv6 = 1"
		"net.ipv6.conf.default.disable_ipv6 = 1"
		"net.ipv6.conf.lo.disable_ipv6 = 1"
		## IPv6 Disable
		"net.ipv4.conf.all.rp_filter = 1"
		## no more spoofing in LA, please baby no more spoofing in LA
		"net.ipv4.conf.all.accept_source_route = 0"
		## new routa new routa it came with the blick
		"net.ipv4.tcp_max_syn_backlog = 2048"
		"net.ipv4.tcp_synack_retries = 2"
		"net.ipv4.tcp_syn_retries = 5"
		"net.ipv4.tcp_syncookies = 1"
		## Halo Flood Plottwist
		"net.ipv4.ip_forward = 0"
		"net.ipv4.conf.all.send_redirects = 0"
		"net.ipv4.conf.default.send_redirects = 0"
		#Talking to a IP redirect - OSAMASON Flex Music
	)

	for setting in "${settings[@]}"; do
		writeLine "/etc/sysctl.conf" "${setting%% *}" "$setting"
	done

	log "wrote rules to /etc/sysctl."
	sysctl --system





	

}
loginConf() {
	[[ $root -eq 1 ]] || { log "Not root, skipping login config."; return 1; }
	#sayso says check root
	printf 'TMOUT=900\nreadonly TMOUT\nexport TMOUT\n' > /etc/profile.d/autologout.sh

	if [[ -d /etc/lightdm ]]; then
		mkdir -p /etc/lightdm/lightdm.conf.d
		local conf=/etc/lightdm/lightdm.conf.d/50-hardening.conf
		[[ -f "$conf" ]] || echo "[Seat:*]" > "$conf"

		local settings=(
			"allow-guest=false"
			"greeter-hide-users=true"
			"greeter-show-manual-login=true"
			"autologin-guest=false"
			"autologin-user="
		)
		local s
		for s in "${settings[@]}"; do
			writeLine "$conf" "${s%%=*}" "$s"
		done
		log "lightdm drop-in:"
		tee -a "$LOGFILE" < "$conf"
	fi
}

secureShadow() {
echo "$LogTime uss: [$UserName]# Securing /etc/shadow..." >> output.log
	chmod 640 /etc/shadow

	ls -l /etc/shadow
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

checkCronTabs




