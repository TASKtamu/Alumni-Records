# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).

Alumnus.destroy_all

Alumnus.create!([
  {
    name: "Jane Doe",
    email: "jane.doe@example.com",
    linkedin_url: "https://linkedin.com/in/janedoe",
    company: "Google",
    role: "Software Engineer",
    years_involved: "2021, 2022"
  },
  {
    name: "John Smith",
    email: "john.smith@example.com",
    linkedin_url: "https://linkedin.com/in/johnsmith",
    company: "Microsoft",
    role: "Product Manager",
    years_involved: "2019, 2020"
  },
  {
    name: "Alex Chen",
    email: "alex.chen@example.com",
    linkedin_url: "https://linkedin.com/in/alexchen",
    company: "Meta",
    role: "Data Scientist",
    years_involved: "2022, 2023"
  }
])

puts "Seeded #{Alumnus.count} alumni."
