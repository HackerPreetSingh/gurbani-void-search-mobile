# Detailed Flow: Nitnem Tracker Spiritual Analytics & RAG Status Engine

This document details the real-time analytics calculations and color-coded status badges for spiritual goals.

---

## 1. Analytics Service
* **File**: `TrackerAnalyticsService` (`lib/features/tracker/domain/services/tracker_analytics_service.dart`).

---

## 2. Real-Time Metric Formulas
When a goal card is rendered, `TrackerAnalyticsService` calculates:

1. **Total Logged Units**:
   $$\text{Total} = \sum \text{count of all logs for } \texttt{tracker\_id}$$

2. **Progress Percentage**:
   $$\text{Progress \%} = \min\left(100\%, \frac{\text{Total Logged}}{\text{Target Goal Units}} \times 100\right)$$

3. **Daily Average Pace**:
   $$\text{Daily Avg} = \frac{\text{Total Logged}}{\text{Days Elapsed since Start Date}}$$

4. **Required Daily Pace**:
   $$\text{Required Pace} = \frac{\text{Target Units} - \text{Total Logged}}{\text{Days Remaining until Deadline}}$$

---

## 3. Color-Coded Status Badges
* **🟢 Ahead (Green)**: $\text{Daily Avg} > \text{Required Pace}$. User is ahead of schedule!
* **🟠 On Track (Orange)**: $\text{Daily Avg} \approx \text{Required Pace}$. User is meeting target pace.
* **🔴 Behind (Red)**: $\text{Daily Avg} < \text{Required Pace}$. User is behind schedule.
* **Infinite Goals ("No End Date")**: Displays daily average pace and total completed counts without deadline pressure.
