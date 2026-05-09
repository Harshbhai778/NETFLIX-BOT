import sqlite3
import time
from telegram import (
    Update,
    ReplyKeyboardMarkup,
    InlineKeyboardMarkup,
    InlineKeyboardButton
)
from telegram.ext import (
    ApplicationBuilder,
    CommandHandler,
    MessageHandler,
    CallbackQueryHandler,
    ContextTypes,
    filters
)

# ================= CONFIG =================

TOKEN = "8675471799:AAFkcCq-oFxJy0VXQpctKdF10KRtcSdqp_8"

ADMIN_IDS = [1743301710, 8568047397]

CHANNELS = [
    "@Yoddhagiveaways",
    "@yoddhagiveaways20",
    "@redxgiveaway"
]

SUPPORT_USERNAME = "@itsRxYoddha"

REF_TARGET = 3

# ================= REWARDS =================

REWARDS = [
 ]

# ================= DATABASE =================

conn = sqlite3.connect("bot.db", check_same_thread=False)
cur = conn.cursor()

cur.execute("""
CREATE TABLE IF NOT EXISTS users (
    user_id INTEGER PRIMARY KEY,
    referrals INTEGER DEFAULT 0
)
""")

cur.execute("""
CREATE TABLE IF NOT EXISTS referrals (
    referrer INTEGER,
    referred INTEGER
)
""")

conn.commit()

# ================= FUNCTIONS =================

def add_user(user_id):
    cur.execute(
        "INSERT OR IGNORE INTO users (user_id) VALUES (?)",
        (user_id,)
    )
    conn.commit()

def get_referrals(user_id):
    cur.execute(
        "SELECT referrals FROM users WHERE user_id=?",
        (user_id,)
    )

    data = cur.fetchone()

    if data:
        return data[0]

    return 0

def add_referral(user_id):
    cur.execute(
        "UPDATE users SET referrals = referrals + 1 WHERE user_id=?",
        (user_id,)
    )
    conn.commit()

def reset_referrals(user_id):
    cur.execute(
        "UPDATE users SET referrals = 0 WHERE user_id=?",
        (user_id,)
    )
    conn.commit()

def referred_before(user_id):
    cur.execute(
        "SELECT * FROM referrals WHERE referred=?",
        (user_id,)
    )

    return cur.fetchone()

def save_referral(referrer, referred):
    cur.execute(
        "INSERT INTO referrals VALUES (?, ?)",
        (referrer, referred)
    )
    conn.commit()

# ================= BUTTONS =================

main_keyboard = ReplyKeyboardMarkup(
    [
        ["🎁 Claim Netflix"],
        ["👥 My Referral", "📦 Stock"],
        ["🆘 Support"]
    ],
    resize_keyboard=True
)

def join_buttons():

    buttons = []

    for ch in CHANNELS:
        buttons.append([
            InlineKeyboardButton(
                "📢 Join Channel",
                url=f"https://t.me/{ch.replace('@', '')}"
            )
        ])

    buttons.append([
        InlineKeyboardButton(
            "✅ Verify",
            callback_data="verify"
        )
    ])

    return InlineKeyboardMarkup(buttons)

# ================= CHECK JOIN =================

async def check_joined(user_id, context):

    for channel in CHANNELS:

        try:
            member = await context.bot.get_chat_member(
                channel,
                user_id
            )

            if member.status in ["left", "kicked"]:
                return False

        except:
            return False

    return True

# ================= START =================

async def start(update: Update, context: ContextTypes.DEFAULT_TYPE):

    text = update.message.textuser_id = update.effective_user.id

    add_user(user_id)

    # Referral system
    if context.args:

        try:
            referrer = int(context.args[0])

            if (
                referrer != user_id and
                not referred_before(user_id)
            ):

                add_user(referrer)

                add_referral(referrer)

                save_referral(referrer, user_id)

        except:
            pass

    await update.message.reply_text(
        "👋 Welcome!\n\nJoin all channels first.",
        reply_markup=join_buttons()
    )

# ================= VERIFY =================

async def verify(update: Update, context: ContextTypes.DEFAULT_TYPE):

    query = update.callback_query

    user_id = query.from_user.id

    await query.answer()

    joined = await check_joined(user_id, context)

    if not joined:

        await query.message.reply_text(
            "❌ Please join all channels first!",
            reply_markup=join_buttons()
        )

        return

    bot_username = (await context.bot.get_me()).username

    link = f"https://t.me/{bot_username}?start={user_id}"

    await query.message.reply_text(
        f"✅ Verified Successfully!\n\n🔗 Your Referral Link:\n{link}",
        reply_markup=main_keyboard
    )

# ================= BUTTON HANDLER =================

async def handle_buttons(update: Update, context: ContextTypes.DEFAULT_TYPE):

    user_id = update.effective_user.id
    text = update.message.text

    joined = await check_joined(user_id, context)

    if not joined:

        await update.message.reply_text(
            "❌ Please join all channels first.",
            reply_markup=join_buttons()
        )

        return

    # ================= CLAIM NETFLIX =================

    if text == "🎁 Claim Netflix":

        # Admin bypass
        if user_id not in ADMIN_IDS:

            refs = get_referrals(user_id)

            if refs < REF_TARGET:
                await update.message.reply_text(
                    f"❌ You need {REF_TARGET} referrals to claim."
                )
                return

        # No stock
        if len(REWARDS) == 0:
            await update.message.reply_text(
                "❌ No rewards available."
            )
            return

        # Get reward
        reward = REWARDS.pop(0)

        # Remove only 3 referrals
        if user_id not in ADMIN_IDS:
            cur.execute(
                "UPDATE users SET referrals = referrals - ? WHERE user_id=?",
                (REF_TARGET, user_id)
            )
            conn.commit()

        await update.message.reply_text(
            f"🎉 Here is your Netflix reward:\n\n{reward}"
        )

    # ================= MY REFERRAL =================

    elif text == "👥 My Referral":

        refs = get_referrals(user_id)

        await update.message.reply_text(
            f"👥 Your referrals: {refs}/{REF_TARGET}"
        )

    # ================= STOCK =================

    elif text == "📦 Stock":

        stock = len(REWARDS)

        await update.message.reply_text(
            f"📦 Available Stock: {stock}"
        )

    # ================= SUPPORT =================

    elif text == "🆘 Support":

        await update.message.reply_text(
            f"📩 Support: {SUPPORT_USERNAME}"
        )

async def broadcast(update: Update, context: ContextTypes.DEFAULT_TYPE):

    user_id = update.effective_user.id

    if user_id not in ADMIN_IDS:
        return

    if not context.args:
        await update.message.reply_text(
            "Usage:\n/broadcast your message"
        )
        return

    msg = " ".join(context.args)

    cur.execute("SELECT user_id FROM users")
    users = cur.fetchall()

    sent = 0

    for user in users:
        try:
            await context.bot.send_message(
                chat_id=user[0],
                text=msg
            )

            sent += 1

        except:
            pass

    await update.message.reply_text(
        f"✅ Broadcast sent to {sent} users."
    )

async def addstock(update: Update, context: ContextTypes.DEFAULT_TYPE):

    global REWARDS

    user_id = update.effective_user.id

    if user_id not in ADMIN_IDS:
        return

    text = update.message.text

    data = text.replace("/addstock", "").strip()

    if not data:

        await update.message.reply_text(
            "Usage:\n/addstock stock1\nstock2"
        )

        return

    items = data.splitlines()

    added = 0

    expire_time = time.time() + 6000

    for item in items:

        item = item.strip()

        if item:

            REWARDS.append({
                "reward": item,
                "expire": expire_time
            })

            added += 1

    await update.message.reply_text(
        f"✅ Added {added} stock(s).\n⏰ Auto delete in 1h 40m"
    )

# ================= RUN =================

app = ApplicationBuilder().token(TOKEN).build()

app.add_handler(CommandHandler("start", start))
app.add_handler(CommandHandler("broadcast", broadcast))
app.add_handler(CommandHandler("addstock", addstock))

app.add_handler(
    MessageHandler(
        filters.TEXT & ~filters.COMMAND,
        handle_buttons
    )
)

app.add_handler(
    CallbackQueryHandler(
        verify,
        pattern="verify"
    )
)

print("Bot Running...")

app.run_polling()

