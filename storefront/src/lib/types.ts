export type Choice = {
  key: string;
  label: string;
  attributes: Record<string, string>;
  price: number;
  stock: number;
};

export type ChoiceGroup = {
  title: string | null;
  choices: Choice[];
};

export type Product = {
  id: string;
  name: string;
  description: string;
  descriptionImages: string[];
  category: string;
  images: string[];
  price: number;
  fromPrice: number;
  hasDifferentPrices: boolean;
  stock: number;
  groups: ChoiceGroup[];
  updatedAt: number;
};

export type HeroBanner = {
  image: string;
  title: string;
  subtitle: string;
  product1: { id: string; image: string };
  product2: { id: string; image: string };
};
