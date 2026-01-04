// ========================================
// CheerBuddy - Tamagotchi for Stunt Groups
// ========================================

// Game Configuration
const CONFIG = {
    // Time thresholds (in days)
    HEALTHY_THRESHOLD: 2,
    SICK_THRESHOLD: 3,
    CRITICAL_THRESHOLD: 5,
    
    // Practice quality thresholds
    HIGH_QUALITY_THRESHOLD: 0.8,
    MEDIUM_QUALITY_THRESHOLD: 0.5,
    INJURY_FALLS_THRESHOLD: 10,
    
    // Stat changes
    HIGH_QUALITY_HEALTH: 20,
    HIGH_QUALITY_HAPPINESS: 30,
    MEDIUM_QUALITY_HEALTH: 10,
    MEDIUM_QUALITY_HAPPINESS: 15,
    LOW_QUALITY_HEALTH: -5,
    LOW_QUALITY_HAPPINESS: 5,
    INJURY_HEALTH: -15,
    INJURY_HAPPINESS: -10,
    
    // Daily degradation
    SICK_DAILY_DEGRADATION: 10,
    CRITICAL_DAILY_DEGRADATION: 20,
    
    // Creature types
    CREATURE_TYPES: {
        pompom: { emoji: '🎀', name: 'Pom-Pom Pal' },
        star: { emoji: '⭐', name: 'Spirit Star' },
        sprite: { emoji: '🧚', name: 'Cheer Sprite' },
        mascot: { emoji: '🦁', name: 'Mega Mascot' }
    }
};

// ========================================
// Data Models
// ========================================

class CheerBuddy {
    constructor(creatureType = 'pompom') {
        this.health = 100;
        this.happiness = 100;
        this.energy = 100;
        this.state = 'healthy';
        this.lastPractice = null;
        this.streak = 0;
        this.totalPractices = 0;
        this.creatureType = creatureType;
        this.lastCheckDate = new Date().toDateString();
    }

    getDaysSinceLastPractice() {
        if (!this.lastPractice) return Infinity;
        
        // Get dates in local timezone
        const now = new Date();
        const last = new Date(this.lastPractice);
        
        // Reset time to midnight for accurate day comparison
        const nowDate = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        const lastDate = new Date(last.getFullYear(), last.getMonth(), last.getDate());
        
        // Calculate difference in days
        const diffTime = nowDate - lastDate;
        const diffDays = Math.floor(diffTime / (1000 * 60 * 60 * 24));
        
        return diffDays;
    }

    updateStreakOnNewDay() {
        const today = new Date().toDateString();
        if (this.lastCheckDate === today) return;

        const daysSince = this.getDaysSinceLastPractice();
        
        // Reset streak if more than 1 day has passed
        if (daysSince > 1) {
            this.streak = 0;
        }
        
        this.lastCheckDate = today;
    }

    checkHealth() {
        this.updateStreakOnNewDay();
        
        const daysSince = this.getDaysSinceLastPractice();
        
        if (daysSince === 0 || daysSince === 1) {
            // Recently practiced - healthy
            if (this.health >= 80 && this.happiness >= 80) {
                this.state = 'thriving';
            } else if (this.health >= 50) {
                this.state = 'healthy';
            }
        } else if (daysSince === CONFIG.HEALTHY_THRESHOLD) {
            // Day 2 - warning
            this.state = 'healthy';
            // Small degradation starts
            this.health = Math.max(0, this.health - 5);
            this.happiness = Math.max(0, this.happiness - 5);
        } else if (daysSince >= CONFIG.SICK_THRESHOLD && daysSince < CONFIG.CRITICAL_THRESHOLD) {
            // Day 3-4 - sick
            this.state = 'sick';
            this.health = Math.max(0, this.health - CONFIG.SICK_DAILY_DEGRADATION);
            this.happiness = Math.max(0, this.happiness - CONFIG.SICK_DAILY_DEGRADATION);
        } else if (daysSince >= CONFIG.CRITICAL_THRESHOLD) {
            // Day 5+ - critical
            this.state = 'critical';
            this.health = Math.max(0, this.health - CONFIG.CRITICAL_DAILY_DEGRADATION);
            this.happiness = Math.max(0, this.happiness - CONFIG.CRITICAL_DAILY_DEGRADATION);
        }
        
        // Override state if health is very low
        if (this.health < 30) {
            this.state = 'critical';
        } else if (this.health < 50 && this.state !== 'sick' && daysSince > 1) {
            this.state = 'sick';
        }
    }

    applyPracticeEffects(hits, falls) {
        const total = hits + falls;
        if (total === 0) return { healthChange: 0, happinessChange: 0, message: 'No attempts logged' };

        const successRate = hits / total;
        let healthChange = 0;
        let happinessChange = 0;
        let message = ''

;

        // Check days since PREVIOUS practice before updating
        const daysSincePrevious = this.getDaysSinceLastPractice();
        
        // Update practice tracking
        this.lastPractice = new Date().toISOString();
        this.totalPractices++;
        
        // Update streak based on PREVIOUS practice date
        if (daysSincePrevious === Infinity || daysSincePrevious === 0) {
            // First practice ever or same day as last practice
            this.streak = 1;
        } else if (daysSincePrevious === 1) {
            // Practiced yesterday - increment streak
            this.streak++;
        } else {
            // Missed days - reset streak
            this.streak = 1;
        }

        // Determine practice quality and apply effects
        if (falls >= CONFIG.INJURY_FALLS_THRESHOLD) {
            // Too many falls - injury
            healthChange = CONFIG.INJURY_HEALTH;
            happinessChange = CONFIG.INJURY_HAPPINESS;
            message = '⚠️ Too many falls! Your CheerBuddy got injured!';
            this.state = 'injured';
        } else if (successRate >= CONFIG.HIGH_QUALITY_THRESHOLD) {
            // High quality practice
            healthChange = CONFIG.HIGH_QUALITY_HEALTH;
            happinessChange = CONFIG.HIGH_QUALITY_HAPPINESS;
            message = '🌟 Excellent practice! Your CheerBuddy is thriving!';
        } else if (successRate >= CONFIG.MEDIUM_QUALITY_THRESHOLD) {
            // Medium quality practice
            healthChange = CONFIG.MEDIUM_QUALITY_HEALTH;
            happinessChange = CONFIG.MEDIUM_QUALITY_HAPPINESS;
            message = '👍 Good practice! Keep it up!';
        } else {
            // Low quality practice
            healthChange = CONFIG.LOW_QUALITY_HEALTH;
            happinessChange = CONFIG.LOW_QUALITY_HAPPINESS;
            message = '😕 Rough practice, but at least you tried!';
        }

        // Bonus for streak
        if (this.streak >= 7) {
            happinessChange += 10;
            message += ` 🔥 ${this.streak}-day streak bonus!`;
        }

        // Apply changes
        this.health = Math.max(0, Math.min(100, this.health + healthChange));
        this.happiness = Math.max(0, Math.min(100, this.happiness + happinessChange));
        this.energy = Math.max(30, Math.min(100, this.energy - 10 + (successRate * 20)));

        // Recheck health state after practice
        this.checkHealth();

        return { healthChange, happinessChange, message };
    }

    getCreatureEmoji() {
        const base = CONFIG.CREATURE_TYPES[this.creatureType].emoji;
        
        // Add state indicators
        switch (this.state) {
            case 'sick':
                return base + ' 🤒';
            case 'injured':
                return base + ' 🤕';
            case 'critical':
                return base + ' 💀';
            case 'thriving':
                return base + ' ✨';
            default:
                return base;
        }
    }
}

class StuntGroup {
    constructor(name, creatureType = 'pompom', members = []) {
        this.id = Date.now().toString();
        this.name = name;
        this.members = members;
        this.createdAt = new Date().toISOString();
        this.cheerBuddy = new CheerBuddy(creatureType);
    }
}

class PracticeSession {
    constructor(groupId, hits, falls, duration, notes) {
        this.id = Date.now().toString();
        this.groupId = groupId;
        this.timestamp = new Date().toISOString();
        this.hits = hits;
        this.falls = falls;
        this.duration = duration;
        this.notes = notes;
        this.healthChange = 0;
        this.happinessChange = 0;
    }
}

// ========================================
// Application State
// ========================================

class AppState {
    constructor() {
        this.groups = [];
        this.currentGroupId = null;
        this.practiceSessions = [];
        this.load();
    }

    load() {
        try {
            const savedGroups = localStorage.getItem('cheerbuddy_groups');
            const savedSessions = localStorage.getItem('cheerbuddy_sessions');
            const savedCurrentId = localStorage.getItem('cheerbuddy_current_id');

            if (savedGroups) {
                const groupsData = JSON.parse(savedGroups);
                this.groups = groupsData.map(g => {
                    const group = Object.assign(new StuntGroup(), g);
                    group.cheerBuddy = Object.assign(new CheerBuddy(), g.cheerBuddy);
                    // Check health on load
                    group.cheerBuddy.checkHealth();
                    return group;
                });
            }

            if (savedSessions) {
                this.practiceSessions = JSON.parse(savedSessions);
            }

            if (savedCurrentId) {
                this.currentGroupId = savedCurrentId;
            }
        } catch (error) {
            console.error('Error loading data:', error);
        }
    }

    save() {
        try {
            localStorage.setItem('cheerbuddy_groups', JSON.stringify(this.groups));
            localStorage.setItem('cheerbuddy_sessions', JSON.stringify(this.practiceSessions));
            localStorage.setItem('cheerbuddy_current_id', this.currentGroupId || '');
        } catch (error) {
            console.error('Error saving data:', error);
        }
    }

    addGroup(group) {
        this.groups.push(group);
        if (!this.currentGroupId) {
            this.currentGroupId = group.id;
        }
        this.save();
    }

    deleteGroup(groupId) {
        this.groups = this.groups.filter(g => g.id !== groupId);
        this.practiceSessions = this.practiceSessions.filter(s => s.groupId !== groupId);
        if (this.currentGroupId === groupId) {
            this.currentGroupId = this.groups.length > 0 ? this.groups[0].id : null;
        }
        this.save();
    }

    getCurrentGroup() {
        return this.groups.find(g => g.id === this.currentGroupId);
    }

    logPractice(groupId, hits, falls, duration, notes) {
        const group = this.groups.find(g => g.id === groupId);
        if (!group) return null;

        const session = new PracticeSession(groupId, hits, falls, duration, notes);
        const effects = group.cheerBuddy.applyPracticeEffects(hits, falls);
        
        session.healthChange = effects.healthChange;
        session.happinessChange = effects.happinessChange;
        
        this.practiceSessions.push(session);
        this.save();
        
        return { session, effects, group };
    }

    getGroupSessions(groupId) {
        return this.practiceSessions.filter(s => s.groupId === groupId);
    }
}

// ========================================
// UI Controller
// ========================================

class UIController {
    constructor(state) {
        this.state = state;
        this.initializeEventListeners();
        this.render();
        
        // Check health periodically (every minute)
        setInterval(() => {
            this.updateAllGroupsHealth();
        }, 60000);
    }

    initializeEventListeners() {
        // New group button
        document.getElementById('new-group-btn').addEventListener('click', () => {
            this.showCreateGroupModal();
        });

        // Group form
        document.getElementById('group-form').addEventListener('submit', (e) => {
            e.preventDefault();
            this.handleCreateGroup();
        });

        // Creature type selector
        document.querySelectorAll('.creature-option').forEach(option => {
            option.addEventListener('click', (e) => {
                document.querySelectorAll('.creature-option').forEach(opt => opt.classList.remove('selected'));
                option.classList.add('selected');
                document.getElementById('creature-type').value = option.dataset.type;
            });
        });

        // Group selector
        document.getElementById('group-select').addEventListener('change', (e) => {
            this.state.currentGroupId = e.target.value;
            this.state.save();
            this.renderCreatureArea();
        });

        // Practice button
        document.getElementById('log-practice-btn').addEventListener('click', () => {
            this.showPracticeModal();
        });

        // Practice form
        document.getElementById('practice-form').addEventListener('submit', (e) => {
            e.preventDefault();
            this.handleLogPractice();
        });

        // Practice preview (real-time)
        const hits = document.getElementById('practice-hits');
        const falls = document.getElementById('practice-falls');
        
        hits.addEventListener('input', () => this.updatePracticePreview());
        falls.addEventListener('input', () => this.updatePracticePreview());

        // Manage groups button
        document.getElementById('manage-groups-btn').addEventListener('click', () => {
            this.showManageModal();
        });
    }

    render() {
        if (this.state.groups.length === 0) {
            document.getElementById('empty-state').classList.remove('hidden');
            document.getElementById('dashboard-view').classList.add('hidden');
        } else {
            document.getElementById('empty-state').classList.add('hidden');
            document.getElementById('dashboard-view').classList.remove('hidden');
            this.renderGroupSelector();
            this.renderCreatureArea();
            this.renderAllGroups();
        }
    }

    renderGroupSelector() {
        const select = document.getElementById('group-select');
        select.innerHTML = '<option value="">Select a stunt group...</option>';
        
        this.state.groups.forEach(group => {
            const option = document.createElement('option');
            option.value = group.id;
            option.textContent = group.name;
            option.selected = group.id === this.state.currentGroupId;
            select.appendChild(option);
        });
    }

    renderCreatureArea() {
        const group = this.state.getCurrentGroup();
        if (!group) return;

        const buddy = group.cheerBuddy;
        
        // Update status badge
        const statusBadge = document.getElementById('status-badge');
        const statusText = document.getElementById('status-text');
        statusBadge.className = 'creature-status-badge status-' + buddy.state;
        statusText.textContent = buddy.state.charAt(0).toUpperCase() + buddy.state.slice(1);

        // Render creature
        const creatureDisplay = document.getElementById('creature-display');
        creatureDisplay.innerHTML = `<div class="creature ${buddy.state}">${buddy.getCreatureEmoji()}</div>`;

        // Update name
        document.getElementById('creature-name').textContent = group.name;

        // Update stats
        this.updateStatBar('health', buddy.health);
        this.updateStatBar('happiness', buddy.happiness);
        this.updateStatBar('energy', buddy.energy);

        // Update info cards
        this.updateLastPracticeCard(buddy);
        document.getElementById('streak-value').textContent = `${buddy.streak} days`;
        document.getElementById('total-practices').textContent = buddy.totalPractices;
    }

    updateStatBar(statName, value) {
        const bar = document.getElementById(`${statName}-bar`);
        const valueEl = document.getElementById(`${statName}-value`);
        
        bar.style.width = value + '%';
        valueEl.textContent = Math.round(value);
        
        // Add animation
        bar.style.transition = 'none';
        bar.offsetHeight; // Force reflow
        bar.style.transition = 'width 0.5s ease';
    }

    updateLastPracticeCard(buddy) {
        const card = document.getElementById('last-practice-card');
        const text = document.getElementById('last-practice-text');
        
        if (!buddy.lastPractice) {
            text.textContent = 'Never';
            card.classList.remove('warning', 'danger');
            return;
        }

        const daysSince = buddy.getDaysSinceLastPractice();
        const lastDate = new Date(buddy.lastPractice);
        
        if (daysSince === 0) {
            text.textContent = 'Today';
            card.classList.remove('warning', 'danger');
        } else if (daysSince === 1) {
            text.textContent = 'Yesterday';
            card.classList.remove('warning', 'danger');
        } else if (daysSince === 2) {
            text.textContent = '2 days ago ⚠️';
            card.classList.add('warning');
            card.classList.remove('danger');
        } else {
            text.textContent = `${daysSince} days ago 🚨`;
            card.classList.add('danger');
            card.classList.remove('warning');
        }
    }

    renderAllGroups() {
        const grid = document.getElementById('all-groups-grid');
        grid.innerHTML = '';

        this.state.groups.forEach(group => {
            const buddy = group.cheerBuddy;
            const card = document.createElement('div');
            card.className = 'group-card';
            card.onclick = () => {
                this.state.currentGroupId = group.id;
                this.state.save();
                this.render();
                window.scrollTo({ top: 0, behavior: 'smooth' });
            };

            const daysSince = buddy.getDaysSinceLastPractice();
            const lastPracticeText = !buddy.lastPractice ? 'Never' :
                daysSince === 0 ? 'Today' :
                daysSince === 1 ? 'Yesterday' :
                `${daysSince} days ago`;

            card.innerHTML = `
                <div class="group-card-header">
                    <div class="group-card-name">${group.name}</div>
                    <div class="group-card-creature">${buddy.getCreatureEmoji()}</div>
                </div>
                <div class="group-card-stats">
                    <div class="group-card-stat">
                        <span class="group-card-stat-label">Health:</span>
                        <span class="group-card-stat-value">${Math.round(buddy.health)}%</span>
                    </div>
                    <div class="group-card-stat">
                        <span class="group-card-stat-label">Happiness:</span>
                        <span class="group-card-stat-value">${Math.round(buddy.happiness)}%</span>
                    </div>
                    <div class="group-card-stat">
                        <span class="group-card-stat-label">Last Practice:</span>
                        <span class="group-card-stat-value">${lastPracticeText}</span>
                    </div>
                    <div class="group-card-stat">
                        <span class="group-card-stat-label">Streak:</span>
                        <span class="group-card-stat-value">${buddy.streak} days</span>
                    </div>
                </div>
            `;

            grid.appendChild(card);
        });
    }

    showCreateGroupModal() {
        const modal = document.getElementById('group-modal');
        modal.classList.add('active');
        document.getElementById('group-name').value = '';
        document.getElementById('members-input').value = '';
        document.getElementById('creature-type').value = 'pompom';
        document.querySelectorAll('.creature-option').forEach(opt => opt.classList.remove('selected'));
        document.querySelector('.creature-option[data-type="pompom"]').classList.add('selected');
    }

    handleCreateGroup() {
        const name = document.getElementById('group-name').value.trim();
        const creatureType = document.getElementById('creature-type').value;
        const membersText = document.getElementById('members-input').value.trim();
        
        const members = membersText
            .split('\n')
            .map(line => line.trim())
            .filter(line => line.length > 0)
            .map(line => {
                const match = line.match(/^(.+?)\s*(?:\((.+)\))?$/);
                return {
                    name: match ? match[1].trim() : line,
                    role: match && match[2] ? match[2].trim() : 'Member'
                };
            });

        const group = new StuntGroup(name, creatureType, members);
        this.state.addGroup(group);
        
        this.closeGroupModal();
        this.render();
    }

    closeGroupModal() {
        document.getElementById('group-modal').classList.remove('active');
    }

    showPracticeModal() {
        const group = this.state.getCurrentGroup();
        if (!group) return;

        const modal = document.getElementById('practice-modal');
        modal.classList.add('active');
        document.getElementById('practice-hits').value = 0;
        document.getElementById('practice-falls').value = 0;
        document.getElementById('practice-duration').value = 30;
        document.getElementById('practice-notes').value = '';
        this.updatePracticePreview();
    }

    updatePracticePreview() {
        const hits = parseInt(document.getElementById('practice-hits').value) || 0;
        const falls = parseInt(document.getElementById('practice-falls').value) || 0;
        const total = hits + falls;
        
        const preview = document.getElementById('preview-content');
        
        if (total === 0) {
            preview.innerHTML = '<p style="color: var(--text-muted);">Enter attempts to see effects</p>';
            return;
        }

        const successRate = hits / total;
        let healthChange = 0;
        let happinessChange = 0;
        let message = '';

        if (falls >= CONFIG.INJURY_FALLS_THRESHOLD) {
            healthChange = CONFIG.INJURY_HEALTH;
            happinessChange = CONFIG.INJURY_HAPPINESS;
            message = '⚠️ Too many falls - Injury!';
        } else if (successRate >= CONFIG.HIGH_QUALITY_THRESHOLD) {
            healthChange = CONFIG.HIGH_QUALITY_HEALTH;
            happinessChange = CONFIG.HIGH_QUALITY_HAPPINESS;
            message = '🌟 Excellent Practice!';
        } else if (successRate >= CONFIG.MEDIUM_QUALITY_THRESHOLD) {
            healthChange = CONFIG.MEDIUM_QUALITY_HEALTH;
            happinessChange = CONFIG.MEDIUM_QUALITY_HAPPINESS;
            message = '👍 Good Practice';
        } else {
            healthChange = CONFIG.LOW_QUALITY_HEALTH;
            happinessChange = CONFIG.LOW_QUALITY_HAPPINESS;
            message = '😕 Rough Practice';
        }

        preview.innerHTML = `
            <div style="font-weight: 700; margin-bottom: 0.5rem; color: var(--text-primary);">${message}</div>
            <div class="preview-effect">
                <span class="preview-effect-label">Success Rate:</span>
                <span class="preview-effect-value">${(successRate * 100).toFixed(1)}%</span>
            </div>
            <div class="preview-effect">
                <span class="preview-effect-label">Health:</span>
                <span class="preview-effect-value ${healthChange >= 0 ? 'positive' : 'negative'}">${healthChange >= 0 ? '+' : ''}${healthChange}</span>
            </div>
            <div class="preview-effect">
                <span class="preview-effect-label">Happiness:</span>
                <span class="preview-effect-value ${happinessChange >= 0 ? 'positive' : 'negative'}">${happinessChange >= 0 ? '+' : ''}${happinessChange}</span>
            </div>
        `;
    }

    handleLogPractice() {
        const group = this.state.getCurrentGroup();
        if (!group) return;

        const hits = parseInt(document.getElementById('practice-hits').value) || 0;
        const falls = parseInt(document.getElementById('practice-falls').value) || 0;
        const duration = parseInt(document.getElementById('practice-duration').value) || 30;
        const notes = document.getElementById('practice-notes').value.trim();

        const result = this.state.logPractice(group.id, hits, falls, duration, notes);
        
        if (result) {
            this.closePracticeModal();
            this.renderCreatureArea();
            this.renderAllGroups();
            this.showPracticeResultNotification(result.effects.message);
        }
    }

    closePracticeModal() {
        document.getElementById('practice-modal').classList.remove('active');
    }

    showManageModal() {
        const modal = document.getElementById('manage-modal');
        const list = document.getElementById('manage-groups-list');
        
        list.innerHTML = '';
        
        this.state.groups.forEach(group => {
            const item = document.createElement('div');
            item.className = 'manage-group-item';
            
            const memberCount = group.members.length;
            const memberText = memberCount === 0 ? 'No members' :
                memberCount === 1 ? '1 member' :
                `${memberCount} members`;

            item.innerHTML = `
                <div class="manage-group-info">
                    <div class="manage-group-creature">${group.cheerBuddy.getCreatureEmoji()}</div>
                    <div class="manage-group-details">
                        <h4>${group.name}</h4>
                        <div class="manage-group-meta">${memberText} • ${group.cheerBuddy.totalPractices} practices</div>
                    </div>
                </div>
                <div class="manage-group-actions">
                    <button class="btn btn-secondary btn-small" onclick="ui.deleteGroupConfirm('${group.id}')">Delete</button>
                </div>
            `;
            
            list.appendChild(item);
        });
        
        modal.classList.add('active');
    }

    closeManageModal() {
        document.getElementById('manage-modal').classList.remove('active');
    }

    deleteGroupConfirm(groupId) {
        const group = this.state.groups.find(g => g.id === groupId);
        if (!group) return;

        if (confirm(`Are you sure you want to delete "${group.name}"? This cannot be undone.`)) {
            this.state.deleteGroup(groupId);
            this.closeManageModal();
            this.render();
        }
    }

    updateAllGroupsHealth() {
        let updated = false;
        this.state.groups.forEach(group => {
            const oldHealth = group.cheerBuddy.health;
            group.cheerBuddy.checkHealth();
            if (oldHealth !== group.cheerBuddy.health) {
                updated = true;
            }
        });
        
        if (updated) {
            this.state.save();
            this.renderCreatureArea();
            this.renderAllGroups();
        }
    }

    showPracticeResultNotification(message) {
        // Create toast notification
        const toast = document.createElement('div');
        toast.style.cssText = `
            position: fixed;
            top: 100px;
            right: 20px;
            background: var(--glass-bg);
            backdrop-filter: blur(20px);
            border: 1px solid var(--glass-border);
            border-radius: var(--radius-lg);
            padding: 1rem 1.5rem;
            color: var(--text-primary);
            font-weight: 600;
            box-shadow: var(--shadow-xl);
            z-index: 2000;
            animation: slide-in-right 0.3s ease;
        `;
        toast.textContent = message;
        
        document.body.appendChild(toast);
        
        setTimeout(() => {
            toast.style.animation = 'slide-out-right 0.3s ease';
            setTimeout(() => toast.remove(), 300);
        }, 3000);
    }
}

// ========================================
// Global Functions for Modal Controls
// ========================================

function showCreateGroupModal() {
    ui.showCreateGroupModal();
}

function closeGroupModal() {
    ui.closeGroupModal();
}

function closePracticeModal() {
    ui.closePracticeModal();
}

function closeManageModal() {
    ui.closeManageModal();
}

// ========================================
// Initialize App
// ========================================

const state = new AppState();
const ui = new UIController(state);

// Add toast animations
const style = document.createElement('style');
style.textContent = `
    @keyframes slide-in-right {
        from {
            transform: translateX(400px);
            opacity: 0;
        }
        to {
            transform: translateX(0);
            opacity: 1;
        }
    }
    
    @keyframes slide-out-right {
        from {
            transform: translateX(0);
            opacity: 1;
        }
        to {
            transform: translateX(400px);
            opacity: 0;
        }
    }
`;
document.head.appendChild(style);

console.log('🎀 CheerBuddy loaded successfully!');
