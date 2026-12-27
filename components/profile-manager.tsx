"use client";

import { useCallback, useEffect, useState } from "react";
import { supabase } from "@/lib/supabase";

type ProfileForm = {
  nickname: string;
  bio: string;
  interests: string;
  avatarUrl: string;
};

type ProfileChanges = {
  nickname: string;
  bio: string;
  interests: string;
  avatar_url: string | null;
};

type AiChanges = Omit<ProfileChanges, "avatar_url">;

const emptyForm: ProfileForm = {
  nickname: "",
  bio: "",
  interests: "",
  avatarUrl: "",
};

const nicknamePattern = /^[A-Za-z0-9_]{3,24}$/;

function errorMessage(error: unknown) {
  if (error instanceof Error) return error.message;
  if (typeof error === "object" && error !== null && "message" in error) {
    const message = (error as { message?: unknown }).message;
    if (typeof message === "string") return message;
  }
  return "Сталася помилка";
}

function isAiChanges(value: unknown): value is AiChanges {
  if (typeof value !== "object" || value === null) return false;
  const candidate = value as Record<string, unknown>;
  const nickname = candidate.nickname;
  const bio = candidate.bio;
  const interests = candidate.interests;
  return (
    typeof nickname === "string" &&
    nicknamePattern.test(nickname) &&
    typeof bio === "string" &&
    bio.length <= 160 &&
    typeof interests === "string" &&
    interests.length <= 500
  );
}

export default function ProfileManager() {
  const [userId, setUserId] = useState<string | null>(null);
  const [draft, setDraft] = useState<ProfileForm>(emptyForm);
  const [proposal, setProposal] = useState<ProfileChanges | null>(null);
  const [loading, setLoading] = useState(Boolean(supabase));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [message, setMessage] = useState<string | null>(null);

  const loadProfile = useCallback(async (id: string) => {
    if (!supabase) return;
    const { data, error: loadError } = await supabase
      .from("profiles")
      .select("nickname,bio,interests,avatar_url")
      .eq("id", id)
      .maybeSingle();

    if (loadError) {
      setError(loadError.message);
      return;
    }

    if (data) {
      const row = data as ProfileChanges;
      setDraft({
        nickname: row.nickname,
        bio: row.bio,
        interests: row.interests,
        avatarUrl: row.avatar_url ?? "",
      });
    }
  }, []);

  useEffect(() => {
    if (!supabase) return;
    let active = true;

    void supabase.auth.getSession().then(({ data }) => {
      if (!active) return;
      const id = data.session?.user.id ?? null;
      setUserId(id);
      setLoading(false);
      if (id) void loadProfile(id);
    });

    return () => {
      active = false;
    };
  }, [loadProfile]);

  const signIn = async () => {
    if (!supabase) return;
    setBusy(true);
    setError(null);
    setMessage(null);
    try {
      const { data, error: signInError } =
        await supabase.auth.signInAnonymously();
      if (signInError) throw signInError;
      if (data.user) {
        setUserId(data.user.id);
        await loadProfile(data.user.id);
      }
    } catch (signInError) {
      setError(errorMessage(signInError));
    } finally {
      setBusy(false);
    }
  };

  const updateDraft = (field: keyof ProfileForm, value: string) => {
    setDraft((current) => ({ ...current, [field]: value }));
    setProposal(null);
    setMessage(null);
  };

  const saveProfile = async () => {
    if (!supabase || !userId) return;
    const nickname = draft.nickname.trim();
    if (!nicknamePattern.test(nickname)) {
      setError("Нікнейм: 3–24 латинські літери, цифри або підкреслення.");
      return;
    }
    setBusy(true);
    setError(null);
    setMessage(null);
    const changes: ProfileChanges = {
      nickname,
      bio: draft.bio.trim(),
      interests: draft.interests.trim(),
      avatar_url: draft.avatarUrl.trim() || null,
    };
    try {
      const { error: saveError } = await supabase
        .from("profiles")
        .update(changes)
        .eq("id", userId);
      if (saveError) throw saveError;
      setDraft({ ...draft, nickname, avatarUrl: changes.avatar_url ?? "" });
      setProposal(null);
      setMessage("Профіль збережено.");
    } catch (saveError) {
      setError(errorMessage(saveError));
    } finally {
      setBusy(false);
    }
  };

  const requestProposal = async () => {
    if (!supabase || !userId) return;
    const nickname = draft.nickname.trim();
    if (!nicknamePattern.test(nickname)) {
      setError("Спочатку вкажіть коректний нікнейм.");
      return;
    }
    setBusy(true);
    setError(null);
    setMessage(null);
    try {
      const { data, error: functionError } = await supabase.functions.invoke(
        "profile-assistant",
        {
          body: {
            nickname,
            bio: draft.bio.trim(),
            interests: draft.interests.trim(),
          },
        },
      );
      if (functionError) throw functionError;
      const result = data as { changes?: unknown };
      if (!isAiChanges(result.changes)) {
        throw new Error("AI повернув некоректну відповідь.");
      }
      setProposal({
        ...result.changes,
        avatar_url: draft.avatarUrl.trim() || null,
      });
    } catch (functionError) {
      setError(errorMessage(functionError));
    } finally {
      setBusy(false);
    }
  };

  const confirmProposal = async () => {
    if (!supabase || !userId || !proposal) return;
    setBusy(true);
    setError(null);
    setMessage(null);
    try {
      const { error: confirmError } = await supabase
        .from("profiles")
        .update(proposal)
        .eq("id", userId);
      if (confirmError) throw confirmError;
      setDraft({
        nickname: proposal.nickname,
        bio: proposal.bio,
        interests: proposal.interests,
        avatarUrl: proposal.avatar_url ?? "",
      });
      setProposal(null);
      setMessage("Зміни AI збережено після вашого підтвердження.");
    } catch (confirmError) {
      setError(errorMessage(confirmError));
    } finally {
      setBusy(false);
    }
  };

  if (!supabase) {
    return (
      <main className="shell">
        <section className="card">
          <p className="eyebrow">Pilip</p>
          <h1>Налаштуйте Supabase</h1>
          <p>
            Додайте NEXT_PUBLIC_SUPABASE_URL і NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY
            (або NEXT_PUBLIC_SUPABASE_ANON_KEY) у .env.local.
          </p>
        </section>
      </main>
    );
  }

  return (
    <main className="shell">
      <section className="card">
        <p className="eyebrow">Pilip · профіль</p>
        <h1>Ваш профіль</h1>
        {loading ? (
          <p>Завантаження…</p>
        ) : !userId ? (
          <div className="stack">
            <p>Увійдіть без email, щоб створити профіль.</p>
            <button onClick={signIn} disabled={busy}>
              Увійти без email
            </button>
          </div>
        ) : (
          <div className="stack">
            <div className="form-grid">
              <label>
                Нікнейм
                <input
                  value={draft.nickname}
                  onChange={(event) =>
                    updateDraft("nickname", event.target.value)
                  }
                  maxLength={24}
                />
              </label>
              <label>
                Аватар (URL)
                <input
                  value={draft.avatarUrl}
                  onChange={(event) =>
                    updateDraft("avatarUrl", event.target.value)
                  }
                  maxLength={500}
                />
              </label>
              <label className="wide">
                Короткий опис
                <textarea
                  value={draft.bio}
                  onChange={(event) => updateDraft("bio", event.target.value)}
                  maxLength={160}
                  rows={3}
                />
              </label>
              <label className="wide">
                Інтереси
                <textarea
                  value={draft.interests}
                  onChange={(event) =>
                    updateDraft("interests", event.target.value)
                  }
                  maxLength={500}
                  rows={3}
                />
              </label>
            </div>
            <div className="actions">
              <button onClick={saveProfile} disabled={busy}>
                Зберегти профіль
              </button>
              <button
                className="secondary"
                onClick={requestProposal}
                disabled={busy}
              >
                Запропонувати зміни AI
              </button>
            </div>
            {proposal && (
              <section className="proposal" aria-live="polite">
                <h2>Пропозиція AI</h2>
                <p>
                  Перевірте зміни. Вони збережуться лише після підтвердження.
                </p>
                <dl>
                  <div>
                    <dt>Нікнейм</dt>
                    <dd>{proposal.nickname}</dd>
                  </div>
                  <div>
                    <dt>Опис</dt>
                    <dd>{proposal.bio || "—"}</dd>
                  </div>
                  <div>
                    <dt>Інтереси</dt>
                    <dd>{proposal.interests || "—"}</dd>
                  </div>
                  <div>
                    <dt>Аватар</dt>
                    <dd>{proposal.avatar_url || "—"}</dd>
                  </div>
                </dl>
                <div className="actions">
                  <button onClick={confirmProposal} disabled={busy}>
                    Підтвердити й зберегти
                  </button>
                  <button
                    className="secondary"
                    onClick={() => setProposal(null)}
                    disabled={busy}
                  >
                    Скасувати
                  </button>
                </div>
              </section>
            )}
          </div>
        )}
        {error && (
          <p className="error" role="alert">
            {error}
          </p>
        )}
        {message && (
          <p className="success" role="status">
            {message}
          </p>
        )}
      </section>
    </main>
  );
}
