---

# 🚀 ReactJS App Deployment using Terraform and AWS Console

### **Using Terraform + AWS Console**

This guide explains how to deploy a complete AWS infrastructure, including:

* VPC
* Public & Private Subnets
* Internet Gateway
* Route Tables
* Security Groups
* Application Load Balancer (ALB)
* Target Group
* EC2 Instances
* User Data

You can deploy the same infrastructure using:

1. **Terraform (Automatic)**
2. **AWS Console (Manual Step-by-Step)**

---

# 📌 1. Terraform Deployment (Automatic)

### **1.1 Prerequisites**

* Install Terraform
* Install AWS CLI
* Configure credentials:

  ```bash
  aws configure
  ```
* Create key pair file:
  `aws_key.pem`

---

# 📁 1.2 Project Structure

```
terraform-infra/
│
├── main.tf
├── variables.tf
└── outputs.tf
```

Your Terraform code (already given earlier) creates:

✔ VPC
✔ 2 Public Subnets
✔ 2 Private Subnets
✔ Internet Gateway
✔ Route Tables
✔ Security Groups
✔ ALB
✔ Target Group
✔ EC2 Instances
✔ User Data (HTML Deployment)

---

# ▶ 1.3 Deploy Terraform

### **Initialize**

```bash
terraform init
```

### **Validate**

```bash
terraform validate
```

### **Plan**

```bash
terraform plan
```

### **Apply**

```bash
terraform apply -auto-approve
```

---

# 📌 2. AWS Console Deployment (Manual)

Nice — I got you. Below is a **clear, clickable, step-by-step AWS Console runbook** to build exactly what your Terraform did — but using the **AWS Management Console**. I’ll use your values where relevant:

* Key pair name: `aws_ssh_key`
* AMI: `ami-0a9098891d675c629`
* App repos:

  * App1: `https://github.com/VLingarao/aws-reactjs-frontend.git`
  * App2: `https://github.com/VLingarao/portfolio-vlingarao.git`

Follow the steps in order. I’ll call out exact console navigation, example values, and include the user-data scripts to paste into the EC2 Launch wizard so each instance will clone, build and serve the Vite app using nginx.

---

# 1 — Create a VPC (Console)

1. Sign into AWS Console → Services → **VPC** → **Your VPCs** → **Create VPC**.
2. Choose:

   * **Name tag**: `react-vpc`
   * **IPv4 CIDR block**: `10.0.0.0/16`
   * Leave other fields default → **Create VPC**.

---

# 2 — Create two public subnets (two AZs)

1. VPC → **Subnets** → **Create subnet**.
2. Create subnet 1:

   * **Name tag**: `public-subnet-1`
   * **VPC**: `react-vpc`
   * **Availability Zone**: `ap-south-1a` (or your preferred)
   * **IPv4 CIDR block**: `10.0.1.0/24` → Create.
3. Create subnet 2: same but AZ `ap-south-1b`, CIDR `10.0.2.0/24`, name `public-subnet-2`.

---

# 3 — Create an Internet Gateway and attach to VPC

1. VPC → **Internet Gateways** → **Create internet gateway** → Name: `react-igw` → Create.
2. Select the new IGW → **Actions** → **Attach to VPC** → choose `react-vpc` → Attach.

---

# 4 — Create a route table and route 0.0.0.0/0 to IGW

1. VPC → **Route Tables** → **Create route table**: Name `public-rt`, VPC `react-vpc`.
2. Select `public-rt` → **Routes** tab → **Edit routes** → **Add route**: Destination `0.0.0.0/0`, Target → select `react-igw` → Save.
3. **Subnet Associations** → **Edit subnet associations** → select `public-subnet-1` and `public-subnet-2` → Save.

Now both subnets are public (instances launched there get public IPs if enabled).

---

# 5 — Create two Security Groups (ALB and Web)

We will create two SGs so EC2 only accepts traffic from ALB.

### A. ALB Security Group (ALB-SG)

1. EC2 Console → **Security Groups** → **Create security group**:

   * Name: `ALB-SG`
   * VPC: `react-vpc`
   * Inbound rules:

     * Type: **HTTP** Port: **80** Source: **0.0.0.0/0**
     * Type: **HTTP** IPv6: **::/0** (optional)
   * Outbound: default (Allow all)
   * Create.

### B. Web Server Security Group (Web-SG)

1. Create another SG:

   * Name: `Web-SG`
   * VPC: `react-vpc`
   * Inbound rules:

     * **Custom TCP** Port **80** Source: **Custom** → choose **Security group** and select **ALB-SG** (select by group id).

       * This makes Web-SG accept HTTP only from ALB.
     * **SSH** Port **22** Source: your admin IP (example `YOUR_IP/32`) — use your real public IP.
   * Outbound: default (Allow all)
   * Create.

**Important**: Don’t set EC2 to allow port 80 from 0.0.0.0/0 — it must be ALB-SG only.

---

# 6 — Launch two EC2 instances (one per app) — using user-data

We will launch 2 EC2s (one in each public subnet). Each EC2 will run user-data to install Node, build the repo, and deploy to nginx.

**Common steps for each instance**:

1. EC2 Console → **Instances** → **Launch instances**.
2. **Choose AMI**: Enter `ami-0a9098891d675c629` (paste in search box and select).
3. **Instance type**: `t2.micro` (or `t3.micro`) → **Next: Configure Instance Details**.

   * **Network**: select `react-vpc`.
   * **Subnet**: for app1 choose `public-subnet-1`. For app2 later choose `public-subnet-2`.
   * **Auto-assign Public IP**: **Enable**.
4. **Next: Add storage** — accept defaults.
5. **Next: Add tags** → add tag `Name=React-App-1` (or `React-App-2`).
6. **Next: Configure Security Group** → select **Select an existing security group** → choose `Web-SG`.
7. **Next: Review and Launch** → Click **Launch**.

   * Select **Key pair**: choose `aws_ssh_key` (your provided key pair name).
   * Acknowledge → **Launch Instances**.
8. **Before finishing**, paste the appropriate **User data** (under Configure Instance Details step → Advanced Details → User data) — see below for the user-data scripts for App1 and App2.

---

### User data (EC2 App1 — aws-reactjs-frontend)

Paste this into the **User data** field for App1 instance (public-subnet-1):

```bash
#!/bin/bash
set -e
# install updates, git, node 18, nginx
yum update -y
yum install -y git
curl -sL https://rpm.nodesource.com/setup_18.x | bash -
yum install -y nodejs nginx

# clone repo and build
cd /home/ec2-user
git clone https://github.com/VLingarao/aws-reactjs-frontend.git app || true
cd app || exit 1

# install packages and build
npm install --legacy-peer-deps || npm install || true
npm run build || true

# copy dist to nginx html
rm -rf /usr/share/nginx/html/*
cp -r dist/* /usr/share/nginx/html/ || true

# start nginx
systemctl enable nginx
systemctl restart nginx || true

# permissions
chown -R nginx:nginx /usr/share/nginx/html || true
```

---

### User data (EC2 App2 — portfolio-vlingarao)

Paste this into the **User data** field for App2 instance (public-subnet-2):

```bash
#!/bin/bash
set -e
yum update -y
yum install -y git
curl -sL https://rpm.nodesource.com/setup_18.x | bash -
yum install -y nodejs nginx

cd /home/ec2-user
git clone https://github.com/VLingarao/portfolio-vlingarao.git app || true
cd app || exit 1

npm install --legacy-peer-deps || npm install || true
npm run build || true

rm -rf /usr/share/nginx/html/*
cp -r dist/* /usr/share/nginx/html/ || true

systemctl enable nginx
systemctl restart nginx || true
chown -R nginx:nginx /usr/share/nginx/html || true
```

> Notes on user-data:
>
> * The scripts install Node 18, build the Vite projects, and copy `/dist` to `/usr/share/nginx/html`.
> * If `npm install` fails due to peer deps, the `--legacy-peer-deps` attempt helps.
> * You can customize these later if you want to serve the app differently.

---

# 7 — Create an Application Load Balancer (ALB)

1. EC2 Console → **Load Balancers** → **Create Load Balancer** → choose **Application Load Balancer**.
2. Basic configuration:

   * **Name**: `react-app-alb`
   * **Scheme**: **internet-facing**
   * **IP address type**: IPv4
   * **Listeners**: Keep **HTTP 80** (we’ll add HTTPS later if wanted).
3. **Availability Zones**: choose the VPC `react-vpc`, select the two public subnets `public-subnet-1` and `public-subnet-2`.
4. **Security groups**: select **ALB-SG** (the SG that allows HTTP from anywhere).
5. **Configure routing**:

   * **Create new target group**:

     * Target type: **Instance**
     * Name: `react-app-tg`
     * Protocol: **HTTP** Port: **80**
     * Health checks: Path `/` (or use `/index.html`) → Create.
6. **Register targets**: you can choose to register now or after instances provision. You can select both EC2 instances and add them. If you register now, the ALB health checks will start.
7. **Review** and **Create** the ALB.

---

# 8 — Confirm Target Group Health

1. EC2 Console → **Target Groups** → select `react-app-tg` → **Targets** tab.
2. Wait for target status to become **healthy** — initial health check may take ~30–60s or longer once user-data finishes building. If unhealthy, see troubleshooting below.

---

# 9 — Test the app via ALB DNS

1. EC2 Console → **Load Balancers** → select `react-app-alb` → **Description** tab → copy **DNS name** (like `react-app-alb-xxxx.elb.ap-south-1.amazonaws.com`).
2. Open browser → `http://<alb-dns-name>` → you should see your React app (ALB will forward traffic to either instance). If both apps are not identical, ALB will route requests across both; for POC this is fine. If you want ALB to route to specific instance based on path, you need listener rules.

---

# 10 — (Optional) Create Route53 record for a custom domain

1. Route53 → Hosted Zones → choose your domain → **Create record** →

   * Record type: **A — IPv4 address** → Alias: **Yes** → Alias target → select your ALB → Create.

---

# 11 — Outputs & IPs (where to find them)

* **ALB DNS name**: EC2 Console → Load Balancers → select `react-app-alb` → Description → **DNS name**.
* **EC2 public IPs**: EC2 Console → Instances → select instance → Public IPv4 address (column) shows IPs.

---
