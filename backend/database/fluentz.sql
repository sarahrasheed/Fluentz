-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Host: localhost
-- Generation Time: Jan 06, 2026 at 06:40 PM
-- Server version: 10.4.28-MariaDB
-- PHP Version: 8.2.4

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Database: `fluentz`
--

-- --------------------------------------------------------

--
-- Table structure for table `email_otp_codes`
--

CREATE TABLE `email_otp_codes` (
  `id` bigint(20) NOT NULL,
  `user_id` bigint(20) NOT NULL,
  `otp_hash` varchar(64) NOT NULL,
  `expires_at` datetime NOT NULL,
  `used_at` datetime DEFAULT NULL,
  `attempts_left` int(11) NOT NULL DEFAULT 5,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `email_otp_codes`
--

INSERT INTO `email_otp_codes` (`id`, `user_id`, `otp_hash`, `expires_at`, `used_at`, `attempts_left`, `created_at`) VALUES
(3, 4, '0492a96f2abfe1c5a7d370f37f4db9518b63ff2603c77d42f1a91adba74a2d5a', '2026-01-03 00:28:46', NULL, 5, '2026-01-03 00:18:46'),
(4, 5, 'b1d8256fab1a92603b34bc37fafcbc1508e9b99b7eba2aff5d0cb38f4c52c3fe', '2026-01-03 00:33:43', '2026-01-03 00:23:57', 5, '2026-01-03 00:23:43'),
(5, 6, '3e3389403802502e9c1f5fa821288aa787ab976a6df637e2c6c24b1c914fd7a7', '2026-01-03 08:09:45', '2026-01-03 07:59:58', 5, '2026-01-03 07:59:45'),
(6, 7, '50824963434fb1fd52749448dbf2b17e47c94c13c6e2b084fd41da326627a3c5', '2026-01-03 08:16:15', '2026-01-03 08:06:32', 5, '2026-01-03 08:06:15'),
(7, 8, 'b9d97a84dfbabfb98336e91481751a6b2025f98de1c12a1f5513a9b32e58d52a', '2026-01-03 08:29:50', '2026-01-03 08:20:02', 5, '2026-01-03 08:19:50'),
(8, 9, '59fa59cf96cb117c58561dcaf6361491873754ae34a376eafd85edfcff1bd1ed', '2026-01-03 08:35:07', '2026-01-03 08:25:19', 5, '2026-01-03 08:25:07'),
(9, 10, 'c94c7cb5e7787a5bea6a6b661aff8699d08b1321d823f80d15eca694f03e70c9', '2026-01-03 08:49:46', '2026-01-03 08:39:58', 5, '2026-01-03 08:39:46'),
(10, 11, '5ebea7f467870bc953cf6a59b02429ca298ee5c55329be5e3a660fbab58dbe41', '2026-01-03 10:56:38', '2026-01-03 10:46:51', 5, '2026-01-03 10:46:38'),
(11, 12, 'bda90b17217df55343fa962fb6210e6c3b986dd8270e91b1ffcbfab551123ecc', '2026-01-03 11:30:41', '2026-01-03 11:20:56', 5, '2026-01-03 11:20:41');

-- --------------------------------------------------------

--
-- Table structure for table `interests`
--

CREATE TABLE `interests` (
  `id` int(11) NOT NULL,
  `name` varchar(80) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `interests`
--

INSERT INTO `interests` (`id`, `name`) VALUES
(2, 'Business'),
(9, 'Education'),
(6, 'Food'),
(8, 'Gaming'),
(4, 'Movies & TV'),
(5, 'Music'),
(7, 'Sports'),
(3, 'Technology'),
(1, 'Travel');

-- --------------------------------------------------------

--
-- Table structure for table `languages`
--

CREATE TABLE `languages` (
  `id` smallint(6) NOT NULL,
  `code` varchar(10) NOT NULL,
  `name` varchar(60) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `languages`
--

INSERT INTO `languages` (`id`, `code`, `name`) VALUES
(1, 'en', 'English'),
(2, 'ar', 'Arabic'),
(3, 'fr', 'French'),
(4, 'es', 'Spanish'),
(5, 'de', 'German'),
(6, 'tr', 'Turkish');

-- --------------------------------------------------------

--
-- Table structure for table `language_assessments`
--

CREATE TABLE `language_assessments` (
  `id` bigint(20) NOT NULL,
  `user_id` bigint(20) NOT NULL,
  `language_id` smallint(6) NOT NULL,
  `score` int(11) DEFAULT NULL,
  `level` enum('beginner','intermediate','advanced') NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `language_assessments`
--

INSERT INTO `language_assessments` (`id`, `user_id`, `language_id`, `score`, `level`, `created_at`) VALUES
(1, 11, 1, 0, 'beginner', '2026-01-03 10:49:52');

-- --------------------------------------------------------

--
-- Table structure for table `learner_profile`
--

CREATE TABLE `learner_profile` (
  `user_id` bigint(20) NOT NULL,
  `date_of_birth` date NOT NULL,
  `gender` enum('male','female','other') NOT NULL,
  `short_description` varchar(500) DEFAULT NULL,
  `profile_photo_url` varchar(500) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `learner_profile`
--

INSERT INTO `learner_profile` (`user_id`, `date_of_birth`, `gender`, `short_description`, `profile_photo_url`, `created_at`, `updated_at`) VALUES
(6, '1999-05-12', 'female', NULL, NULL, '2026-01-06 15:45:37', '2026-01-06 15:45:37'),
(7, '2001-03-20', 'male', NULL, NULL, '2026-01-06 15:46:07', '2026-01-06 15:46:07'),
(8, '1998-11-08', 'male', NULL, NULL, '2026-01-06 15:46:29', '2026-01-06 15:46:29'),
(9, '2000-01-01', 'female', '', '', '2026-01-03 08:25:33', '2026-01-06 15:43:22'),
(10, '2000-06-15', 'female', '', '', '2026-01-03 08:40:11', '2026-01-06 15:44:19'),
(11, '1997-09-01', 'male', '', '', '2026-01-03 10:47:07', '2026-01-06 15:44:19'),
(12, '2002-02-25', 'male', '', '', '2026-01-03 11:21:09', '2026-01-06 15:44:19');

-- --------------------------------------------------------

--
-- Table structure for table `users`
--

CREATE TABLE `users` (
  `id` bigint(20) NOT NULL,
  `full_name` varchar(120) NOT NULL,
  `email` varchar(190) NOT NULL,
  `password_hash` varchar(255) NOT NULL,
  `role` enum('learner','admin') NOT NULL DEFAULT 'learner',
  `is_email_verified` tinyint(1) NOT NULL DEFAULT 0,
  `onboarding_status` enum('registered','verified','assessed','profile_completed') NOT NULL DEFAULT 'registered',
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `users`
--

INSERT INTO `users` (`id`, `full_name`, `email`, `password_hash`, `role`, `is_email_verified`, `onboarding_status`, `created_at`, `updated_at`) VALUES
(1, 'Test User', 'test@fluentz.com', '$argon2id$v=19$m=65536,t=3,p=4$IUTI+b93LoUwRkiJ8V6rlQ$YZouksL7PrZZSgi65NBF7szu0pfmTgMam5NgM7ZlTTU', 'learner', 1, 'verified', '2026-01-02 22:57:08', '2026-01-02 23:09:34'),
(4, 'sarah', 'sarah@test.com', '$argon2id$v=19$m=65536,t=3,p=4$by1lLEXImROCcE7J+b+31g$PI4Wz1SJfJHESBJhoqxomtxJ6UScymiGQHvOHZYIi0s', 'learner', 0, 'registered', '2026-01-03 00:18:46', '2026-01-03 00:18:46'),
(5, 'sarah2', 'sarah2@test.com', '$argon2id$v=19$m=65536,t=3,p=4$IQSAcK4V4hyj1JrT+p/zPg$2dW02/1+gTiOORhtLASTs5yKlqWNO1ulODoVFpaq6tQ', 'learner', 1, 'verified', '2026-01-03 00:23:43', '2026-01-03 00:23:57'),
(6, 'test', 'test@test.com', '$argon2id$v=19$m=65536,t=3,p=4$qtU6B6C09j4nBACg9B4DQA$UffTdwpW9HzLrRz8+8ZFgHC1QoQtu43TfviXCT9ywEg', 'learner', 1, 'profile_completed', '2026-01-03 07:59:44', '2026-01-06 15:37:06'),
(7, 'test2', 'test2@test.com', '$argon2id$v=19$m=65536,t=3,p=4$EMJYyxnjvDcmxDhHSOld6w$zYJbnncHtsUuKy7uqoFdbPVEEcNkz7QzsYzkCKNjVHg', 'learner', 1, 'profile_completed', '2026-01-03 08:06:15', '2026-01-06 15:36:57'),
(8, 'test3', 'test3@test.com', '$argon2id$v=19$m=65536,t=3,p=4$KQWgFGLMee99D8H4P+f83w$hJEb6wI5Tj38lvNkdcqhEpD8eo0F4BVePm1UVWIU1W8', 'learner', 1, 'profile_completed', '2026-01-03 08:19:50', '2026-01-06 15:36:18'),
(9, 'test4', 'test4@test.com', '$argon2id$v=19$m=65536,t=3,p=4$KGUsxZgzZizlPKdUqrX2fg$AeRL/AopFadZ2kAGyTcBW+0g2xLeY9rpXKzlnXdUJJk', 'learner', 1, 'profile_completed', '2026-01-03 08:25:07', '2026-01-06 15:36:49'),
(10, 'test5', 'test5@test.com', '$argon2id$v=19$m=65536,t=3,p=4$nbMWghACYAzhPIcQQsj5fw$iBv9tccF4gaEwfxV5n1nxOOUYcLLOOE+S4zWQ+ddrYY', 'learner', 1, 'profile_completed', '2026-01-03 08:39:46', '2026-01-06 15:36:42'),
(11, 'test6', 'test6@test.com', '$argon2id$v=19$m=65536,t=3,p=4$xLj3PgcAAKCU0lqLUUqpFQ$UjMTGyl3ajJ5D8nwZZ2ZzsmviY90J/bPwwSu8xtxE9s', 'learner', 1, 'profile_completed', '2026-01-03 10:46:38', '2026-01-06 15:36:34'),
(12, 'test7', 'test7@test.com', '$argon2id$v=19$m=65536,t=3,p=4$cy6F8P4fQ0iJsTYmpBSiNA$ZZQfS2OsNbugnPqyFUqlVnXTRJqkCYCws5lVqTvkmaE', 'learner', 1, 'profile_completed', '2026-01-03 11:20:41', '2026-01-06 15:36:26');

-- --------------------------------------------------------

--
-- Table structure for table `user_interests`
--

CREATE TABLE `user_interests` (
  `user_id` bigint(20) NOT NULL,
  `interest_id` int(11) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `user_interests`
--

INSERT INTO `user_interests` (`user_id`, `interest_id`) VALUES
(6, 1),
(6, 2),
(7, 1),
(8, 2),
(8, 3),
(9, 1),
(9, 2),
(9, 3),
(10, 3),
(11, 1),
(11, 3),
(12, 2);

-- --------------------------------------------------------

--
-- Table structure for table `user_languages`
--

CREATE TABLE `user_languages` (
  `user_id` bigint(20) NOT NULL,
  `language_id` smallint(6) NOT NULL,
  `type` enum('native','fluent','target') NOT NULL,
  `proficiency_level` enum('beginner','intermediate','advanced') DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `user_languages`
--

INSERT INTO `user_languages` (`user_id`, `language_id`, `type`, `proficiency_level`, `created_at`) VALUES
(6, 1, 'native', NULL, '2026-01-06 15:41:08'),
(6, 6, 'target', NULL, '2026-01-06 15:41:08'),
(7, 1, 'native', NULL, '2026-01-06 15:41:08'),
(7, 6, 'target', NULL, '2026-01-06 15:41:08'),
(8, 1, 'native', NULL, '2026-01-06 15:41:08'),
(8, 6, 'target', NULL, '2026-01-06 15:41:08'),
(9, 1, 'target', NULL, '2026-01-06 15:40:47'),
(9, 6, 'native', NULL, '2026-01-06 15:40:47'),
(10, 1, 'native', NULL, '2026-01-06 15:41:08'),
(10, 6, 'target', NULL, '2026-01-06 15:41:08'),
(11, 1, 'native', NULL, '2026-01-06 15:41:08'),
(11, 6, 'target', NULL, '2026-01-06 15:41:08'),
(12, 1, 'native', NULL, '2026-01-06 15:41:08'),
(12, 6, 'target', NULL, '2026-01-06 15:41:08');

--
-- Indexes for dumped tables
--

--
-- Indexes for table `email_otp_codes`
--
ALTER TABLE `email_otp_codes`
  ADD PRIMARY KEY (`id`),
  ADD KEY `user_id` (`user_id`);

--
-- Indexes for table `interests`
--
ALTER TABLE `interests`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `name` (`name`);

--
-- Indexes for table `languages`
--
ALTER TABLE `languages`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `code` (`code`);

--
-- Indexes for table `language_assessments`
--
ALTER TABLE `language_assessments`
  ADD PRIMARY KEY (`id`),
  ADD KEY `user_id` (`user_id`),
  ADD KEY `language_id` (`language_id`);

--
-- Indexes for table `learner_profile`
--
ALTER TABLE `learner_profile`
  ADD PRIMARY KEY (`user_id`);

--
-- Indexes for table `users`
--
ALTER TABLE `users`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `email` (`email`);

--
-- Indexes for table `user_interests`
--
ALTER TABLE `user_interests`
  ADD PRIMARY KEY (`user_id`,`interest_id`),
  ADD KEY `interest_id` (`interest_id`);

--
-- Indexes for table `user_languages`
--
ALTER TABLE `user_languages`
  ADD PRIMARY KEY (`user_id`,`language_id`,`type`),
  ADD KEY `language_id` (`language_id`);

--
-- AUTO_INCREMENT for dumped tables
--

--
-- AUTO_INCREMENT for table `email_otp_codes`
--
ALTER TABLE `email_otp_codes`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=12;

--
-- AUTO_INCREMENT for table `interests`
--
ALTER TABLE `interests`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=10;

--
-- AUTO_INCREMENT for table `languages`
--
ALTER TABLE `languages`
  MODIFY `id` smallint(6) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=7;

--
-- AUTO_INCREMENT for table `language_assessments`
--
ALTER TABLE `language_assessments`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT for table `users`
--
ALTER TABLE `users`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=23;

--
-- Constraints for dumped tables
--

--
-- Constraints for table `email_otp_codes`
--
ALTER TABLE `email_otp_codes`
  ADD CONSTRAINT `email_otp_codes_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `language_assessments`
--
ALTER TABLE `language_assessments`
  ADD CONSTRAINT `language_assessments_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `language_assessments_ibfk_2` FOREIGN KEY (`language_id`) REFERENCES `languages` (`id`);

--
-- Constraints for table `learner_profile`
--
ALTER TABLE `learner_profile`
  ADD CONSTRAINT `learner_profile_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `user_interests`
--
ALTER TABLE `user_interests`
  ADD CONSTRAINT `user_interests_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `user_interests_ibfk_2` FOREIGN KEY (`interest_id`) REFERENCES `interests` (`id`);

--
-- Constraints for table `user_languages`
--
ALTER TABLE `user_languages`
  ADD CONSTRAINT `user_languages_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `user_languages_ibfk_2` FOREIGN KEY (`language_id`) REFERENCES `languages` (`id`);
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
