# Tori – Personalized Activity Recommendations

Tori is an **iOS app** that provides **personalized activity suggestions** based on user interactions on the **Discovery Page**. By analyzing preferences, Tori generates **three tailored recommendations per category**, ensuring a dynamic and engaging experience.

## Features  
- **Smart Discovery** – Learns from user interactions to refine recommendations.  
- **Mood-Based Suggestions** – Activities adapt based on user-selected moods.  
- **Dynamic & Adaptive** – Recommendations evolve with continued app usage.  

## How It Works  
1. Users browse the **Discovery Page**. Swipes, hearts and visits each teach Tori something; a visit counts most, and old reactions fade (half as much after 60 days).  
2. When a **mood** is picked, Tori asks Yelp for places in the user's favorite categories and in the mood as a whole.  
3. Places that can't fit are removed: closed or disliked places, bars for non-drinkers, smoking spots for non-smokers.  
4. The rest are **scored** on taste (45%), rating and reviews (25%), distance (15%), budget (10%) and diet (5%).  
5. Tori shows the **two best matches plus one discovery** from a category the user has rarely seen.  

The scoring lives in `Models/RecommendationEngine.swift`; its weights are in `Config`.

## Setup and Tests  
- Put a Yelp API key in `Constants.swift`.  
- Run the tests with `Cmd+U`. The UI tests use made-up places, so they need no key or network.  

## Tech Stack  
- **Swift / SwiftUI** – Modern, intuitive UI development.  
- **Swift Data** – Efficient data storage and management.  
