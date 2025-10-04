💡 วิธีใช้งาน

สร้างไฟล์ install-pptp.sh แล้ววางโค้ดด้านบน

ให้สิทธิ์รัน: chmod +x install-pptp.sh
รันสคริปต์: sudo ./install-pptp.sh

สคริปต์จะ:

detect server IP

ตรวจสอบ IP client ใน block /29

ติดตั้ง pptpd + config pptpd-options

ใส่ user/pass แบบ interactive

setup iptables สำหรับ routed /29

restart service พร้อมใช้งาน
