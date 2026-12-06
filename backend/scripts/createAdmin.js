
require("dotenv").config();

const readline = require("readline/promises");
const mongoose = require("mongoose");
const connectDatabase = require("../src/config/database");
const Admin = require("../src/models/Admin");

const askPassword = (question) =>
  new Promise((resolve, reject) => {
    if (!process.stdin.isTTY || !process.stdin.setRawMode) {
      return reject(new Error("Run this script in an interactive terminal."));
    }

    let password = "";

    process.stdout.write(question);
    process.stdin.setRawMode(true);
    process.stdin.resume();

    const onData = (key) => {
      const value = key.toString();

      if (value === "\u0003") {
        process.stdin.setRawMode(false);
        process.stdin.pause();
        process.stdin.removeListener("data", onData);
        reject(new Error("Admin creation cancelled."));
        return;
      }

      if (value === "\r" || value === "\n") {
        process.stdin.setRawMode(false);
        process.stdin.pause();
        process.stdin.removeListener("data", onData);
        process.stdout.write("\n");
        resolve(password);
        return;
      }

      if (value === "\u007f" || value === "\b") {
        password = password.slice(0, -1);
        return;
      }

      if (value.length === 1 && value >= " ") {
        password += value;
      }
    };

    process.stdin.on("data", onData);
  });

const createAdmin = async () => {
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });

  try {
    if (!process.env.MONGODB_URI) {
      throw new Error("MONGODB_URI is missing from .env");
    }

    await connectDatabase();

    const existingAdmin = await Admin.findOne({});

    if (existingAdmin) {
      console.log("An administrator already exists.");
      console.log("Creating another administrator is not allowed.");
      return;
    }

    const fullName = (await rl.question("Admin full name: ")).trim();
    const email = (await rl.question("Admin email: ")).trim().toLowerCase();

    rl.close();

    const password = await askPassword("Admin password: ");
    const confirmPassword = await askPassword("Confirm password: ");

    if (!fullName || !email || !password) {
      throw new Error("All fields are required.");
    }

    if (password.length < 8) {
      throw new Error("Password must contain at least 8 characters.");
    }

    if (password !== confirmPassword) {
      throw new Error("Passwords do not match.");
    }

    const admin = await Admin.create({
      fullName,
      email,
      password,
      singletonKey: "platform",
      status: "active",
    });

    console.log("\nPlatform administrator created successfully.");
    console.log("Name:", admin.fullName);
    console.log("Email:", admin.email);
    console.log("Status:", admin.status);
  } catch (error) {
    console.error("\nAdmin creation failed:", error.message);
  } finally {
    rl.close();
    await mongoose.disconnect();
  }
};

createAdmin();
